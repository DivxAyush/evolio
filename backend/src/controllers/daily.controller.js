import { dailyService } from '../services/daily.service.js';
import { sendSuccess } from '../utils/response.js';

export const dailyController = {
  async getToday(req, res, next) {
    try {
      const data = await dailyService.getDailyView(req.user.id, req.user.timezone, {
        planId: req.query.planId || null,
      });
      return sendSuccess(res, {
        message: 'Today tasks fetched successfully.',
        data,
      });
    } catch (err) {
      return next(err);
    }
  },

  async getByDate(req, res, next) {
    try {
      const data = await dailyService.getDailyView(req.user.id, req.user.timezone, {
        date: req.params.date,
        planId: req.query.planId || null,
      });
      return sendSuccess(res, {
        message: 'Daily tasks fetched successfully.',
        data,
      });
    } catch (err) {
      return next(err);
    }
  },

  async setCompletion(req, res, next) {
    try {
      const data = await dailyService.setTaskCompletion(
        req.user.id,
        req.params.date,
        req.params.taskId,
        req.body
      );
      return sendSuccess(res, {
        message: req.body.isCompleted
          ? 'Task marked as completed.'
          : 'Task completion undone.',
        data,
      });
    } catch (err) {
      return next(err);
    }
  },

  async markMissedAlertsRead(req, res, next) {
    try {
      const data = await dailyService.markMissedAlertsRead(
        req.user.id,
        req.user.timezone,
        { upToDate: req.body?.upToDate || null }
      );
      return sendSuccess(res, {
        message: 'Missed alerts marked as read.',
        data,
      });
    } catch (err) {
      return next(err);
    }
  },
};
