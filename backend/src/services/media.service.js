import crypto from 'node:crypto';
import sharp from 'sharp';
import { getCloudinary, isCloudinaryConfigured } from '../config/cloudinary.js';
import { env } from '../config/env.js';
import {
  ALLOWED_IMAGE_MIME_TYPES,
  MAX_IMAGE_PIXELS,
  MEDIA_LIFECYCLE,
  MEDIA_PURPOSES,
} from '../constants/index.js';
import { DailyTask } from '../models/DailyTask.js';
import { FoodLog } from '../models/FoodLog.js';
import { Media } from '../models/Media.js';
import { Plan } from '../models/Plan.js';
import { TaskVersion } from '../models/TaskVersion.js';
import { User } from '../models/User.js';
import {
  ForbiddenError,
  NotFoundError,
  ServiceUnavailableError,
  ValidationError,
} from '../utils/errors.js';
import { logger } from '../utils/logger.js';

const PURPOSE_FOLDERS = {
  [MEDIA_PURPOSES.PROFILE]: 'profiles',
  [MEDIA_PURPOSES.PLAN_COVER]: 'plans',
  [MEDIA_PURPOSES.TASK]: 'tasks',
  [MEDIA_PURPOSES.FOOD_SCAN]: 'food-scans',
};

const SHARP_FORMAT_TO_MIME = {
  jpeg: 'image/jpeg',
  png: 'image/png',
  webp: 'image/webp',
};

export async function validateAndOptimizeImageBuffer(buffer, { maxWidth = env.MAX_IMAGE_WIDTH, maxHeight = env.MAX_IMAGE_HEIGHT } = {}) {
  if (!Buffer.isBuffer(buffer) || buffer.length === 0) {
    throw new ValidationError('Invalid image file.', [
      { field: 'image', message: 'Image file is empty or missing.' },
    ]);
  }

  let metadata;
  try {
    metadata = await sharp(buffer, { failOn: 'error' }).metadata();
  } catch {
    throw new ValidationError('Corrupted or unsupported image file.', [
      { field: 'image', message: 'Unable to decode image. Please select a valid JPEG, PNG, or WebP file.' },
    ]);
  }

  const detectedMime = SHARP_FORMAT_TO_MIME[metadata.format];
  if (!detectedMime || !ALLOWED_IMAGE_MIME_TYPES.includes(detectedMime)) {
    throw new ValidationError('Unsupported image format.', [
      { field: 'image', message: 'Only JPEG, PNG, and WebP images are supported.' },
    ]);
  }

  if (!metadata.width || !metadata.height || metadata.width < 16 || metadata.height < 16) {
    throw new ValidationError('Invalid image dimensions.', [
      { field: 'image', message: 'Image dimensions are too small.' },
    ]);
  }

  if (metadata.width * metadata.height > MAX_IMAGE_PIXELS) {
    throw new ValidationError('Image resolution is too large.', [
      { field: 'image', message: 'Image resolution exceeds maximum allowed pixel count.' },
    ]);
  }

  const pipeline = sharp(buffer)
    .rotate()
    .resize({
      width: maxWidth,
      height: maxHeight,
      fit: 'inside',
      withoutEnlargement: true,
    });

  let outputBuffer;
  let outputFormat;
  if (metadata.format === 'png') {
    outputBuffer = await pipeline.png({ compressionLevel: 8 }).toBuffer();
    outputFormat = 'png';
  } else if (metadata.format === 'webp') {
    outputBuffer = await pipeline.webp({ quality: 84 }).toBuffer();
    outputFormat = 'webp';
  } else {
    outputBuffer = await pipeline.jpeg({ quality: 84, mozjpeg: true }).toBuffer();
    outputFormat = 'jpeg';
  }

  const outMeta = await sharp(outputBuffer).metadata();
  const maxBytes = env.MAX_IMAGE_SIZE_MB * 1024 * 1024;
  if (outputBuffer.length > maxBytes) {
    throw new ValidationError('Optimized image exceeds maximum size.', [
      { field: 'image', message: `Image must be under ${env.MAX_IMAGE_SIZE_MB} MB.` },
    ]);
  }

  return {
    buffer: outputBuffer,
    format: outputFormat,
    mimeType: SHARP_FORMAT_TO_MIME[outputFormat],
    width: outMeta.width,
    height: outMeta.height,
    bytes: outputBuffer.length,
  };
}

function uploadBufferToCloudinary(cloudinary, buffer, options) {
  return new Promise((resolve, reject) => {
    const stream = cloudinary.uploader.upload_stream(options, (error, result) => {
      if (error) return reject(error);
      return resolve(result);
    });
    stream.end(buffer);
  });
}

export function serializeMedia(media) {
  if (!media) return null;
  const id = media._id.toString();
  return {
    id,
    purpose: media.purpose,
    format: media.format,
    width: media.width,
    height: media.height,
    bytes: media.bytes,
    contentPath: `/api/v1/media/${id}/content`,
    accessPath: `/api/v1/media/${id}/access`,
    createdAt: media.createdAt,
  };
}

export const mediaService = {
  async uploadUserImage({ userId, buffer, purpose }) {
    if (!isCloudinaryConfigured()) {
      throw new ServiceUnavailableError(
        'Image storage service is not configured.',
        'CLOUDINARY_NOT_CONFIGURED'
      );
    }

    const optimized = await validateAndOptimizeImageBuffer(buffer);
    const cloudinary = getCloudinary();
    const subfolder = PURPOSE_FOLDERS[purpose] || 'tasks';
    const folder = `${env.CLOUDINARY_FOLDER}/${subfolder}`;
    const publicId = `${folder}/${userId}-${crypto.randomUUID()}`;

    let uploadResult;
    try {
      uploadResult = await uploadBufferToCloudinary(cloudinary, optimized.buffer, {
        public_id: publicId,
        resource_type: 'image',
        type: env.CLOUDINARY_DELIVERY_TYPE,
        overwrite: false,
      });
    } catch (err) {
      logger.error('Cloudinary upload failed', { errorMessage: err?.message });
      throw new ServiceUnavailableError('Failed to store image. Please try again.');
    }

    try {
      const media = await Media.create({
        userId,
        publicId: uploadResult.public_id,
        assetId: uploadResult.asset_id || null,
        resourceType: uploadResult.resource_type || 'image',
        deliveryType: env.CLOUDINARY_DELIVERY_TYPE,
        format: uploadResult.format || optimized.format,
        width: uploadResult.width || optimized.width,
        height: uploadResult.height || optimized.height,
        bytes: uploadResult.bytes || optimized.bytes,
        purpose,
        lifecycleStatus: MEDIA_LIFECYCLE.ACTIVE,
      });
      return serializeMedia(media);
    } catch (dbErr) {
      // Orphan cleanup if DB save fails after Cloudinary upload succeeded
      try {
        await cloudinary.uploader.destroy(uploadResult.public_id, {
          resource_type: 'image',
          type: env.CLOUDINARY_DELIVERY_TYPE,
        });
      } catch (cleanupErr) {
        logger.error('Orphaned Cloudinary asset cleanup failed', {
          publicId: uploadResult.public_id,
          errorMessage: cleanupErr?.message,
        });
      }
      throw dbErr;
    }
  },

  async assertMediaOwnership(mediaId, userId) {
    if (!mediaId) return null;
    const media = await Media.findOne({
      _id: mediaId,
      lifecycleStatus: MEDIA_LIFECYCLE.ACTIVE,
    }).exec();
    if (!media) {
      throw new NotFoundError('Image not found.');
    }
    if (media.userId.toString() !== userId) {
      throw new ForbiddenError('You do not have permission to use this image.');
    }
    return media;
  },

  async getSignedMediaAccess({ mediaId, userId }) {
    const media = await Media.findById(mediaId).exec();
    if (!media || media.lifecycleStatus === MEDIA_LIFECYCLE.DELETED) {
      throw new NotFoundError('Image not found.');
    }
    if (media.userId.toString() !== userId) {
      throw new ForbiddenError('You do not have permission to access this image.');
    }
    if (!isCloudinaryConfigured()) {
      throw new ServiceUnavailableError('Image storage service is not configured.');
    }

    const cloudinary = getCloudinary();
    const expiresAt = Math.floor(Date.now() / 1000) + 300;
    const signedUrl = cloudinary.url(media.publicId, {
      resource_type: media.resourceType,
      type: media.deliveryType,
      sign_url: true,
      secure: true,
      expires_at: expiresAt,
    });

    return {
      media: serializeMedia(media),
      signedUrl,
      expiresAt: new Date(expiresAt * 1000).toISOString(),
    };
  },

  async fetchMediaStreamPayload({ mediaId, userId }) {
    const { media, signedUrl } = await this.getSignedMediaAccess({ mediaId, userId });
    const response = await fetch(signedUrl);
    if (!response.ok) {
      throw new ServiceUnavailableError('Unable to retrieve image from storage.');
    }
    const arrayBuffer = await response.arrayBuffer();
    return {
      buffer: Buffer.from(arrayBuffer),
      contentType: SHARP_FORMAT_TO_MIME[media.format] || 'image/jpeg',
    };
  },

  async countMediaReferences(mediaId) {
    const [usersCount, plansCount, versionsCount, snapshotsCount, foodLogsCount] = await Promise.all([
      User.countDocuments({ profileMediaId: mediaId }),
      Plan.countDocuments({ coverMediaId: mediaId }),
      TaskVersion.countDocuments({ mediaId }),
      DailyTask.countDocuments({ 'taskSnapshot.mediaId': mediaId }),
      FoodLog.countDocuments({ mediaId }),
    ]);
    return usersCount + plansCount + versionsCount + snapshotsCount + foodLogsCount;
  },

  async deleteMediaIfUnreferenced(mediaId, userId) {
    if (!mediaId) return { deleted: false, reason: 'NO_MEDIA' };
    const media = await Media.findOne({ _id: mediaId, userId }).exec();
    if (!media || media.lifecycleStatus === MEDIA_LIFECYCLE.DELETED) {
      return { deleted: false, reason: 'NOT_FOUND' };
    }

    const refs = await this.countMediaReferences(media._id);
    if (refs > 0) {
      return { deleted: false, reason: 'STILL_REFERENCED', referenceCount: refs };
    }

    const cloudinary = getCloudinary();
    if (cloudinary) {
      try {
        await cloudinary.uploader.destroy(media.publicId, {
          resource_type: media.resourceType,
          type: media.deliveryType,
        });
      } catch (err) {
        logger.warn('Failed to destroy unreferenced Cloudinary asset; marking ORPHANED', {
          mediaId: media._id.toString(),
          errorMessage: err?.message,
        });
        media.lifecycleStatus = MEDIA_LIFECYCLE.ORPHANED;
        await media.save();
        return { deleted: false, reason: 'CLEANUP_DEFERRED' };
      }
    }

    await Media.deleteOne({ _id: media._id }).exec();
    return { deleted: true };
  },

  async deleteAllUserMedia(userId, extraMediaIds = []) {
    const cleanExtraIds = [
      ...new Set(
        (extraMediaIds || [])
          .filter(Boolean)
          .map((id) => id.toString())
      ),
    ];
    const ownerFilter =
      cleanExtraIds.length > 0
        ? { $or: [{ userId }, { _id: { $in: cleanExtraIds } }] }
        : { userId };

    const items = await Media.find({
      ...ownerFilter,
      lifecycleStatus: { $ne: MEDIA_LIFECYCLE.DELETED },
    }).exec();
    const cloudinary = getCloudinary();

    if (cloudinary && items.length > 0) {
      await Promise.allSettled(
        items.map(async (media) => {
          try {
            await cloudinary.uploader.destroy(media.publicId, {
              resource_type: media.resourceType,
              type: media.deliveryType,
            });
          } catch (err) {
            logger.warn(
              'Failed to destroy user Cloudinary asset during account deletion',
              {
                mediaId: media._id.toString(),
                errorMessage: err?.message,
              }
            );
          }
        })
      );
    }
    await Media.deleteMany(ownerFilter).exec();
  },
};
