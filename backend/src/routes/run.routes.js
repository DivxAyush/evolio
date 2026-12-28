import { Router } from 'express';
import { z } from 'zod';
import { runController } from '../controllers/run.controller.js';
import { requireAuth } from '../middleware/auth.middleware.js';
import { validate } from '../middleware/validate.middleware.js';
import { objectIdSchema } from '../validators/common.validator.js';
import {
  createRunSchema,
  runsCalendarQuerySchema,
  runsDashboardQuerySchema,
  runsQuerySchema,
  syncStepsSchema,
} from '../validators/run.validator.js';

const router = Router();
router.use(requireAuth);

router.get(
  '/',
  validate({ query: runsQuerySchema }),
  runController.listRuns
);

router.post(
  '/',
  validate({ body: createRunSchema }),
  runController.createRun
);

router.get('/summary', runController.getSummary);

router.get(
  '/dashboard',
  validate({ query: runsDashboardQuerySchema }),
  runController.getDashboard
);

router.put(
  '/steps',
  validate({ body: syncStepsSchema }),
  runController.syncSteps
);

router.get(
  '/calendar',
  validate({ query: runsCalendarQuerySchema }),
  runController.getCalendar
);

router.delete(
  '/:runId',
  validate({ params: z.object({ runId: objectIdSchema }) }),
  runController.deleteRun
);

export default router;
