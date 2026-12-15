import { mediaService } from '../services/media.service.js';
import { ValidationError } from '../utils/errors.js';
import { sendSuccess } from '../utils/response.js';

export const mediaController = {
  async upload(req, res, next) {
    try {
      if (!req.file?.buffer) {
        throw new ValidationError('Image file is required.', [
          { field: 'image', message: 'Please attach an image file.' },
        ]);
      }

      const media = await mediaService.uploadUserImage({
        userId: req.user.id,
        buffer: req.file.buffer,
        purpose: req.body.purpose,
      });

      return sendSuccess(res, {
        statusCode: 201,
        message: 'Image uploaded successfully.',
        data: { media },
      });
    } catch (err) {
      return next(err);
    }
  },

  async getAccess(req, res, next) {
    try {
      const access = await mediaService.getSignedMediaAccess({
        mediaId: req.params.mediaId,
        userId: req.user.id,
      });

      return sendSuccess(res, {
        message: 'Media access generated successfully.',
        data: access,
      });
    } catch (err) {
      return next(err);
    }
  },

  async getContent(req, res, next) {
    try {
      const { buffer, contentType } = await mediaService.fetchMediaStreamPayload({
        mediaId: req.params.mediaId,
        userId: req.user.id,
      });
      res.setHeader('Content-Type', contentType);
      res.setHeader('Cache-Control', 'private, max-age=300');
      res.setHeader('X-Content-Type-Options', 'nosniff');
      return res.send(buffer);
    } catch (err) {
      return next(err);
    }
  },

  async remove(req, res, next) {
    try {
      const result = await mediaService.deleteMediaIfUnreferenced(
        req.params.mediaId,
        req.user.id
      );
      return sendSuccess(res, {
        message: result.deleted
          ? 'Image deleted successfully.'
          : 'Image retained because it is still referenced.',
        data: result,
      });
    } catch (err) {
      return next(err);
    }
  },
};
