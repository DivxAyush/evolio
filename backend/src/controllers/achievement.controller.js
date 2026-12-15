import { achievementService } from '../services/achievement.service.js';
import { sendSuccess } from '../utils/response.js';

export const achievementController = {
  async getSummary(req, res, next) {
    try {
      const data = await achievementService.getSummary(req.user.id, req.query);
      return sendSuccess(res, {
        message: 'Achievement summary fetched successfully.',
        data,
      });
    } catch (err) {
      return next(err);
    }
  },

  async getCalendar(req, res, next) {
    try {
      const data = await achievementService.getCalendar(req.user.id, req.query);
      return sendSuccess(res, {
        message: 'Achievement calendar fetched successfully.',
        data,
      });
    } catch (err) {
      return next(err);
    }
  },

  async getDayDetails(req, res, next) {
    try {
      const data = await achievementService.getDayDetails(
        req.user.id,
        req.params.date,
        req.query
      );
      return sendSuccess(res, {
        message: 'Achievement day details fetched successfully.',
        data,
      });
    } catch (err) {
      return next(err);
    }
  },
};
