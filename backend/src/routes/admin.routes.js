import { Router } from 'express';
import { adminController } from '../controllers/admin.controller.js';
import { requireAdmin, requireAuth } from '../middleware/auth.middleware.js';
import { validate } from '../middleware/validate.middleware.js';
import {
  adminPaymentIdParamSchema,
  adminPaymentsQuerySchema,
  adminReplySupportSchema,
  adminReviewPaymentSchema,
  adminSupportIdParamSchema,
  adminToggleProSchema,
  adminUserIdParamSchema,
  adminUsersQuerySchema,
} from '../validators/admin.validator.js';

const router = Router();

router.use(requireAuth, requireAdmin);

router.get('/dashboard', adminController.getDashboard);

router.get(
  '/users',
  validate({ query: adminUsersQuerySchema }),
  adminController.listUsers
);
router.get(
  '/users/:userId/dashboard',
  validate({ params: adminUserIdParamSchema }),
  adminController.getUserDashboard
);
router.post(
  '/users/:userId/pro',
  validate({
    params: adminUserIdParamSchema,
    body: adminToggleProSchema,
  }),
  adminController.toggleUserPro
);
router.delete(
  '/users/:userId',
  validate({ params: adminUserIdParamSchema }),
  adminController.deleteUser
);

router.get(
  '/payments',
  validate({ query: adminPaymentsQuerySchema }),
  adminController.listPayments
);
router.post(
  '/payments/:paymentId/review',
  validate({
    params: adminPaymentIdParamSchema,
    body: adminReviewPaymentSchema,
  }),
  adminController.reviewPayment
);

router.get('/notifications', adminController.getNotifications);
router.post('/notifications/mark-read', adminController.markNotificationsRead);

router.post(
  '/support/:messageId/reply',
  validate({
    params: adminSupportIdParamSchema,
    body: adminReplySupportSchema,
  }),
  adminController.replySupportMessage
);

export default router;
