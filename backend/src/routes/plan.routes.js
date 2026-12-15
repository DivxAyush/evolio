import { Router } from 'express';
import { z } from 'zod';
import { planController } from '../controllers/plan.controller.js';
import { taskController } from '../controllers/task.controller.js';
import { requireAuth } from '../middleware/auth.middleware.js';
import { validate } from '../middleware/validate.middleware.js';
import { objectIdSchema } from '../validators/common.validator.js';
import {
  createPlanSchema,
  listPlansQuerySchema,
  updatePlanSchema,
} from '../validators/plan.validator.js';
import { createTaskSchema } from '../validators/task.validator.js';

const router = Router();
const planIdParam = z.object({ planId: objectIdSchema });

router.use(requireAuth);

router.get('/', validate({ query: listPlansQuerySchema }), planController.list);
router.post('/', validate({ body: createPlanSchema }), planController.create);
router.get('/:planId', validate({ params: planIdParam }), planController.getById);
router.patch('/:planId', validate({ params: planIdParam, body: updatePlanSchema }), planController.update);
router.delete('/:planId', validate({ params: planIdParam }), planController.remove);

// Nested plan task routes
router.get('/:planId/tasks', validate({ params: planIdParam }), taskController.listByPlan);
router.post('/:planId/tasks', validate({ params: planIdParam, body: createTaskSchema }), taskController.create);

export default router;
