import { Router } from 'express';
import { z } from 'zod';
import { dailyController } from '../controllers/daily.controller.js';
import { requireAuth } from '../middleware/auth.middleware.js';
import { validate } from '../middleware/validate.middleware.js';
import { localDateSchema, objectIdSchema } from '../validators/common.validator.js';
import { dailyQuerySchema, setCompletionSchema } from '../validators/daily.validator.js';

const router = Router();

router.use(requireAuth);

router.get('/today', validate({ query: dailyQuerySchema }), dailyController.getToday);
router.post(
  '/missed-alerts/read',
  validate({
    body: z
      .object({ upToDate: localDateSchema.optional() })
      .optional()
      .default({}),
  }),
  dailyController.markMissedAlertsRead
);
router.get(
  '/:date',
  validate({
    params: z.object({ date: localDateSchema }),
    query: dailyQuerySchema,
  }),
  dailyController.getByDate
);
router.put(
  '/:date/tasks/:taskId/completion',
  validate({
    params: z.object({
      date: localDateSchema,
      taskId: objectIdSchema,
    }),
    body: setCompletionSchema,
  }),
  dailyController.setCompletion
);

export default router;
