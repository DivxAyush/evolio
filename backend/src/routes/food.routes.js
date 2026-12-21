import { Router } from 'express';
import { foodController } from '../controllers/food.controller.js';
import { requireAuth, requirePro } from '../middleware/auth.middleware.js';
import { aiRateLimiter } from '../middleware/rate-limit.middleware.js';
import { uploadSingleImage } from '../middleware/upload.middleware.js';

const router = Router();

router.use(requireAuth);

router.post(
  '/analyze',
  requirePro,
  aiRateLimiter,
  uploadSingleImage('image'),
  foodController.analyze
);
router.get('/quota', foodController.getQuota);

export default router;
