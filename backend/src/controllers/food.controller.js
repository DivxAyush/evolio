import { performance } from 'node:perf_hooks';
import { foodAnalysisService } from '../services/food-analysis.service.js';
import { ValidationError } from '../utils/errors.js';
import { sendSuccess } from '../utils/response.js';
import { recordMetric, trackServerEvent } from '../utils/telemetry.js';

export const foodController = {
  async analyze(req, res, next) {
    const startedAt = performance.now();
    const plan = req.user?.isPro || req.user?.isAdmin ? 'pro' : 'free';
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

      const durationMs = Math.round((performance.now() - startedAt) * 10) / 10;
      recordMetric('ai.food_scan', 1, { outcome: 'success', plan });
      recordMetric('ai.food_scan.duration_ms', durationMs, { outcome: 'success', plan });
      trackServerEvent('ai_food_scanned', { plan, durationMs }, req);

      return sendSuccess(res, {
        message: 'Food photograph analyzed successfully.',
        data: result,
      });
    } catch (err) {
      recordMetric('ai.food_scan', 1, { outcome: 'error', plan });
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
