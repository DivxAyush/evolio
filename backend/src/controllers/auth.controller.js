import { authService } from '../services/auth.service.js';
import { sendSuccess } from '../utils/response.js';

export const authController = {
  async register(req, res, next) {
    try {
      const result = await authService.register(req.body);
      return sendSuccess(res, {
        statusCode: 201,
        message: 'Account created successfully.',
        data: result,
      });
    } catch (err) {
      return next(err);
    }
  },

  async login(req, res, next) {
    try {
      const result = await authService.login(req.body);
      return sendSuccess(res, {
        statusCode: 200,
        message: 'Signed in successfully.',
        data: result,
      });
    } catch (err) {
      return next(err);
    }
  },

  async refresh(req, res, next) {
    try {
      const result = await authService.refresh(req.body);
      return sendSuccess(res, {
        statusCode: 200,
        message: 'Session refreshed successfully.',
        data: result,
      });
    } catch (err) {
      return next(err);
    }
  },

  async logout(req, res, next) {
    try {
      await authService.logout(req.body || {});
      return sendSuccess(res, {
        statusCode: 200,
        message: 'Logged out successfully.',
      });
    } catch (err) {
      return next(err);
    }
  },
};
