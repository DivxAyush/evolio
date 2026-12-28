import { adminService } from '../services/admin.service.js';
import { sendSuccess } from '../utils/response.js';
import { recordMetric, trackServerEvent } from '../utils/telemetry.js';

export const adminController = {
  async getDashboard(_req, res, next) {
    try {
      const data = await adminService.getDashboard();
      return sendSuccess(res, {
        message: 'Admin dashboard fetched.',
        data,
      });
    } catch (err) {
      return next(err);
    }
  },

  async listUsers(req, res, next) {
    try {
      const users = await adminService.listUsers(req.query);
      return sendSuccess(res, {
        message: 'Users fetched.',
        data: { users },
      });
    } catch (err) {
      return next(err);
    }
  },

  async getUserDashboard(req, res, next) {
    try {
      const dashboard = await adminService.getUserDashboard(req.params.userId);
      return sendSuccess(res, {
        message: 'User dashboard fetched.',
        data: dashboard,
      });
    } catch (err) {
      return next(err);
    }
  },

  async toggleUserPro(req, res, next) {
    try {
      const user = await adminService.toggleUserPro(req.params.userId, req.body);
      const action = req.body.grant ? 'grant' : 'revoke';
      recordMetric('pro.admin_toggle', 1, { action });
      trackServerEvent('admin_pro_toggled', { action }, req);
      return sendSuccess(res, {
        message: req.body.grant
          ? 'Evo Pass activated for user.'
          : 'Evo Pass revoked for user.',
        data: { user },
      });
    } catch (err) {
      return next(err);
    }
  },

  async deleteUser(req, res, next) {
    try {
      const result = await adminService.deleteUser(req.params.userId);
      recordMetric('admin.user_deleted', 1);
      trackServerEvent('admin_user_deleted', {}, req);
      return sendSuccess(res, {
        message: 'User account and all associated data permanently deleted.',
        data: result,
      });
    } catch (err) {
      return next(err);
    }
  },

  async listPayments(req, res, next) {
    try {
      const payments = await adminService.listPayments(req.query);
      return sendSuccess(res, {
        message: 'Payment requests fetched.',
        data: { payments },
      });
    } catch (err) {
      return next(err);
    }
  },

  async reviewPayment(req, res, next) {
    try {
      const payment = await adminService.reviewPayment(
        req.params.paymentId,
        req.user.id,
        req.body
      );
      const decision = req.body.action === 'APPROVE' ? 'approved' : 'rejected';
      recordMetric('payment.reviewed', 1, { decision });
      trackServerEvent('payment_reviewed', { decision }, req);
      return sendSuccess(res, {
        message:
          req.body.action === 'APPROVE'
            ? 'Payment approved and 1-month Pro activated.'
            : 'Payment rejected.',
        data: { payment },
      });
    } catch (err) {
      return next(err);
    }
  },

  async getNotifications(_req, res, next) {
    try {
      const feed = await adminService.getNotificationsFeed();
      return sendSuccess(res, {
        message: 'Admin notifications fetched.',
        data: feed,
      });
    } catch (err) {
      return next(err);
    }
  },

  async markNotificationsRead(_req, res, next) {
    try {
      const result = await adminService.markNotificationsRead();
      return sendSuccess(res, {
        message: 'Notifications marked as read.',
        data: result,
      });
    } catch (err) {
      return next(err);
    }
  },

  async replySupportMessage(req, res, next) {
    try {
      const supportMessage = await adminService.replySupportMessage(
        req.params.messageId,
        req.user.id,
        req.body
      );
      return sendSuccess(res, {
        message: 'Reply saved.',
        data: { supportMessage },
      });
    } catch (err) {
      return next(err);
    }
  },
};
