import { MEDIA_LIFECYCLE } from '../constants/index.js';
import { Media } from '../models/Media.js';
import { Plan } from '../models/Plan.js';
import { getCloudinary } from '../config/cloudinary.js';
import { logger } from '../utils/logger.js';
import { reconcilePlanAchievements } from '../services/achievement.service.js';

export async function runDailyReconciliationPass(now = new Date()) {
  const plans = await Plan.find({ archivedAt: null }).exec();
  let reconciledCount = 0;

  for (const plan of plans) {
    const created = await reconcilePlanAchievements(plan, now);
    reconciledCount += created.length;
  }

  return { plansChecked: plans.length, recordsCreated: reconciledCount };
}

export async function cleanupOrphanedMedia() {
  const cloudinary = getCloudinary();
  if (!cloudinary) return { cleaned: 0 };

  const orphans = await Media.find({
    lifecycleStatus: MEDIA_LIFECYCLE.ORPHANED,
  })
    .limit(50)
    .exec();

  let cleaned = 0;
  for (const media of orphans) {
    try {
      await cloudinary.uploader.destroy(media.publicId, {
        resource_type: media.resourceType,
        type: media.deliveryType,
      });
      await Media.deleteOne({ _id: media._id }).exec();
      cleaned += 1;
    } catch (err) {
      logger.warn('Orphaned media cleanup retry failed', {
        mediaId: media._id.toString(),
        errorMessage: err?.message,
      });
    }
  }
  // Remove any leftover tombstone metadata rows to keep MongoDB compact.
  await Media.deleteMany({ lifecycleStatus: MEDIA_LIFECYCLE.DELETED }).exec();
  return { cleaned };
}
