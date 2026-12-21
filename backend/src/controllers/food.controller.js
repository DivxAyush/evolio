import { foodAnalysisService } from '../services/food-analysis.service.js';
import { ValidationError } from '../utils/errors.js';
import { sendSuccess } from '../utils/response.js';

export const foodController = {
  async analyze(req, res, next) {
    try {
      if (!req.file?.buffer) {
        throw new ValidationError('Food photograph is required.', [
          { field: 'image', message: 'Please capture or select a food photograph.' },
        ]);
      }

      const result = await foodAnalysisService.analyzeFoodImage({
        userId: req.user.id,
        userTimezone: req.user.timezone,
        isPro: Boolean(req.user.isPro || req.user.isAdmin),
        buffer: req.file.buffer,
      });

      return sendSuccess(res, {
        message: 'Food photograph analyzed successfully.',
        data: result,
      });
    } catch (err) {
      return next(err);
    }
  },

  async getQuota(req, res, next) {
    try {
      const quota = await foodAnalysisService.getQuotaStatus(
        req.user.id,
        req.user.timezone,
        Boolean(req.user.isPro || req.user.isAdmin)
      );
      return sendSuccess(res, {
        message: 'AI scan quota fetched successfully.',
        data: { quota },
      });
    } catch (err) {
      return next(err);
    }
  },
};
