import { Router } from 'express';
import { userController } from '../controllers/user.controller.js';
import { requireAuth } from '../middleware/auth.middleware.js';
import { validate } from '../middleware/validate.middleware.js';
import {
  changePasswordSchema,
  deleteAccountSchema,
  updatePreferencesSchema,
  updateProfileSchema,
} from '../validators/user.validator.js';

const router = Router();

router.use(requireAuth);

router.get('/me', userController.getMe);
router.patch('/me', validate({ body: updateProfileSchema }), userController.updateMe);
router.patch('/me/preferences', validate({ body: updatePreferencesSchema }), userController.updatePreferences);
router.patch('/me/password', validate({ body: changePasswordSchema }), userController.changePassword);
router.delete('/me', validate({ body: deleteAccountSchema }), userController.deleteAccount);

export default router;
