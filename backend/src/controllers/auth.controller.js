import { authService } from '../services/auth.service.js';
import { sendSuccess } from '../utils/response.js';
import { recordMetric, trackServerEvent } from '../utils/telemetry.js';

export const authController = {
  async register(req, res, next) {
    try {
      const result = await authService.register(req.body);
      recordMetric('auth.register', 1, { outcome: 'success' });
      trackServerEvent('user_registered', { role: result?.user?.role || 'USER' }, req);
      return sendSuccess(res, {
        statusCode: 201,
        message: 'Account created successfully.',
        data: result,
      });
    } catch (err) {
      recordMetric('auth.register', 1, { outcome: 'error' });
      return next(err);
    }
  },

  async login(req, res, next) {
    try {
      const result = await authService.login(req.body);
      const role = result?.user?.isAdmin ? 'admin' : 'user';
      recordMetric('auth.login', 1, { outcome: 'success', role });
      trackServerEvent('user_login', { role }, req);
      return sendSuccess(res, {
        statusCode: 200,
        message: 'Signed in successfully.',
        data: result,
      });
    } catch (err) {
      recordMetric('auth.login', 1, { outcome: 'error' });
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

  async checkWebPortalAccess(req, res, next) {
    try {
      return sendSuccess(res, {
        statusCode: 200,
        message: 'Web Portal access granted.',
        data: {
          webPortalAccess: Boolean(
            req.user?.webPortalAccess || req.user?.isPro || req.user?.isAdmin
          ),
          isPro: Boolean(req.user?.isPro),
          proExpiresAt: req.user?.proExpiresAt || null,
        },
      });
    } catch (err) {
      return next(err);
    }
  },
};
