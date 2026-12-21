import { Router } from 'express';
import { nutritionController } from '../controllers/nutrition.controller.js';
import { requireAuth, requirePro } from '../middleware/auth.middleware.js';
import { validate } from '../middleware/validate.middleware.js';
import {
  createFoodLogSchema,
  foodLogIdParamSchema,
  nutritionCalendarQuerySchema,
  nutritionDailyQuerySchema,
} from '../validators/nutrition.validator.js';

const router = Router();

router.use(requireAuth, requirePro);

router.get(
  '/today',
  validate({ query: nutritionDailyQuerySchema }),
  nutritionController.getDaily
);
router.post(
  '/logs',
  validate({ body: createFoodLogSchema }),
  nutritionController.createLog
);
router.delete(
  '/logs/:logId',
  validate({ params: foodLogIdParamSchema }),
  nutritionController.removeLog
);
router.get(
  '/calendar',
  validate({ query: nutritionCalendarQuerySchema }),
  nutritionController.getCalendar
);

export default router;
