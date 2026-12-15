import { Router } from 'express';
import { z } from 'zod';
import { achievementController } from '../controllers/achievement.controller.js';
import { requireAuth } from '../middleware/auth.middleware.js';
import { validate } from '../middleware/validate.middleware.js';
import {
  achievementCalendarQuerySchema,
  achievementDayQuerySchema,
  achievementSummaryQuerySchema,
} from '../validators/achievement.validator.js';
import { localDateSchema } from '../validators/common.validator.js';

const router = Router();

router.use(requireAuth);

router.get(
  '/summary',
  validate({ query: achievementSummaryQuerySchema }),
  achievementController.getSummary
);
router.get(
  '/calendar',
  validate({ query: achievementCalendarQuerySchema }),
  achievementController.getCalendar
);
router.get(
  '/day/:date',
  validate({
    params: z.object({ date: localDateSchema }),
    query: achievementDayQuerySchema,
  }),
  achievementController.getDayDetails
);

export default router;
