import { Router } from 'express';
import { z } from 'zod';
import { taskController } from '../controllers/task.controller.js';
import { requireAuth } from '../middleware/auth.middleware.js';
import { validate } from '../middleware/validate.middleware.js';
import { objectIdSchema } from '../validators/common.validator.js';
import { createTaskSchema, updateTaskSchema } from '../validators/task.validator.js';

const router = Router();
const taskIdParam = z.object({ taskId: objectIdSchema });

router.use(requireAuth);

router.get('/', taskController.listDirect);
router.post('/', validate({ body: createTaskSchema }), taskController.createDirect);
router.get('/:taskId', validate({ params: taskIdParam }), taskController.getById);
router.patch('/:taskId', validate({ params: taskIdParam, body: updateTaskSchema }), taskController.update);
router.delete('/:taskId', validate({ params: taskIdParam }), taskController.remove);

export default router;
