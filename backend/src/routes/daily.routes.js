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
