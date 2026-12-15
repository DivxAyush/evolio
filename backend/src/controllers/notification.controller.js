import { userService } from '../services/user.service.js';
import { sendSuccess } from '../utils/response.js';

export const notificationController = {
  async getPreferences(req, res, next) {
    try {
      const preferences = await userService.getNotificationPreferences(req.user.id);
      return sendSuccess(res, {
        message: 'Notification preferences fetched successfully.',
        data: { preferences },
      });
    } catch (err) {
      return next(err);
    }
  },

  async updatePreferences(req, res, next) {
    try {
      const user = await userService.updatePreferences(req.user.id, req.body);
      return sendSuccess(res, {
        message: 'Notification preferences updated successfully.',
        data: { preferences: user.preferences },
      });
    } catch (err) {
      return next(err);
    }
  },
};
