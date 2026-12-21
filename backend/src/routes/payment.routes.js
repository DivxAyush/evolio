import { Router } from 'express';
import { paymentController } from '../controllers/payment.controller.js';
import { requireAuth } from '../middleware/auth.middleware.js';
import { aiRateLimiter } from '../middleware/rate-limit.middleware.js';
import { validate } from '../middleware/validate.middleware.js';
import { submitUpiPaymentSchema } from '../validators/payment.validator.js';

const router = Router();

router.use(requireAuth);

router.get('/config', paymentController.getConfig);
router.post(
  '/upi-request',
  aiRateLimiter,
  validate({ body: submitUpiPaymentSchema }),
  paymentController.submitUpiRequest
);

export default router;
