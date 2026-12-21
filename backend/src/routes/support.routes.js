import { Router } from 'express';
import { supportController } from '../controllers/support.controller.js';
import { requireAuth } from '../middleware/auth.middleware.js';
import { aiRateLimiter } from '../middleware/rate-limit.middleware.js';
import { validate } from '../middleware/validate.middleware.js';
import { createSupportMessageSchema } from '../validators/support.validator.js';

const router = Router();

router.use(requireAuth);

router.get('/messages', supportController.listMyMessages);
router.post(
  '/messages',
  aiRateLimiter,
  validate({ body: createSupportMessageSchema }),
  supportController.createMessage
);

export default router;
