import { userService } from '../services/user.service.js';
import { sendSuccess } from '../utils/response.js';

export const userController = {
  async getMe(req, res, next) {
    try {
      const user = await userService.getProfile(req.user.id);
      return sendSuccess(res, {
        message: 'Profile fetched successfully.',
        data: { user },
      });
    } catch (err) {
      return next(err);
    }
  },

  async updateMe(req, res, next) {
    try {
      const user = await userService.updateProfile(req.user.id, req.body);
      return sendSuccess(res, {
        message: 'Profile updated successfully.',
        data: { user },
      });
    } catch (err) {
      return next(err);
    }
  },

  async updatePreferences(req, res, next) {
    try {
      const user = await userService.updatePreferences(req.user.id, req.body);
      return sendSuccess(res, {
        message: 'Preferences updated successfully.',
        data: { user },
      });
    } catch (err) {
      return next(err);
    }
  },

  async changePassword(req, res, next) {
    try {
      await userService.changePassword(req.user.id, req.body);
      return sendSuccess(res, {
        message: 'Password changed successfully. Please sign in again.',
      });
    } catch (err) {
      return next(err);
    }
  },

  async deleteAccount(req, res, next) {
    try {
      await userService.deleteAccount(req.user.id, req.body);
      return sendSuccess(res, {
        message: 'Account deleted successfully.',
      });
    } catch (err) {
      return next(err);
    }
  },
};
