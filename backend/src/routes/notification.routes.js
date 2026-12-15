import { Router } from 'express';
import { notificationController } from '../controllers/notification.controller.js';
import { requireAuth } from '../middleware/auth.middleware.js';
import { validate } from '../middleware/validate.middleware.js';
import { updatePreferencesSchema } from '../validators/user.validator.js';

const router = Router();

router.use(requireAuth);

router.get('/preferences', notificationController.getPreferences);
router.patch(
  '/preferences',
  validate({ body: updatePreferencesSchema }),
  notificationController.updatePreferences
);

export default router;
