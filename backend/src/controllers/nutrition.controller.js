import { nutritionService } from '../services/nutrition.service.js';
import { sendSuccess } from '../utils/response.js';

export const nutritionController = {
  async getDaily(req, res, next) {
    try {
      const data = await nutritionService.getDailyNutrition(
        req.user.id,
        req.user.timezone,
        { date: req.query.date || null }
      );
      return sendSuccess(res, {
        message: 'Daily nutrition fetched successfully.',
        data,
      });
    } catch (err) {
      return next(err);
    }
  },

  async createLog(req, res, next) {
    try {
      const log = await nutritionService.createFoodLog(
        req.user.id,
        req.user.timezone,
        req.body
      );
      return sendSuccess(res, {
        statusCode: 201,
        message: 'Food intake logged successfully.',
        data: { log },
      });
    } catch (err) {
      return next(err);
    }
  },

  async removeLog(req, res, next) {
    try {
      const result = await nutritionService.deleteFoodLog(
        req.user.id,
        req.params.logId
      );
      return sendSuccess(res, {
        message: 'Food log removed successfully.',
        data: result,
      });
    } catch (err) {
      return next(err);
    }
  },

  async getCalendar(req, res, next) {
    try {
      const data = await nutritionService.getNutritionCalendar(
        req.user.id,
        req.user.timezone,
        {
          year: req.query.year,
          month: req.query.month,
        }
      );
      return sendSuccess(res, {
        message: 'Nutrition calendar fetched successfully.',
        data,
      });
    } catch (err) {
      return next(err);
    }
  },
};
