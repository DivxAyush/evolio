import { taskService } from '../services/task.service.js';
import { sendSuccess } from '../utils/response.js';

export const taskController = {
  async listDirect(req, res, next) {
    try {
      const tasks = await taskService.listUserTasks(req.user.id, req.user.timezone);
      return sendSuccess(res, {
        message: 'Tasks fetched successfully.',
        data: { tasks },
      });
    } catch (err) {
      return next(err);
    }
  },

  async createDirect(req, res, next) {
    try {
      const task = await taskService.createDirectTask(
        req.user.id,
        req.user.timezone,
        req.body
      );
      return sendSuccess(res, {
        statusCode: 201,
        message: 'Task created successfully.',
        data: { task },
      });
    } catch (err) {
      return next(err);
    }
  },

  async listByPlan(req, res, next) {
    try {
      const tasks = await taskService.listPlanTasks(req.user.id, req.params.planId);
      return sendSuccess(res, {
        message: 'Tasks fetched successfully.',
        data: { tasks },
      });
    } catch (err) {
      return next(err);
    }
  },

  async create(req, res, next) {
    try {
      const task = await taskService.createTask(
        req.user.id,
        req.params.planId,
        req.body
      );
      return sendSuccess(res, {
        statusCode: 201,
        message: 'Task created successfully.',
        data: { task },
      });
    } catch (err) {
      return next(err);
    }
  },

  async getById(req, res, next) {
    try {
      const task = await taskService.getTaskDetails(req.user.id, req.params.taskId);
      return sendSuccess(res, {
        message: 'Task fetched successfully.',
        data: { task },
      });
    } catch (err) {
      return next(err);
    }
  },

  async update(req, res, next) {
    try {
      const result = await taskService.updateTask(
        req.user.id,
        req.params.taskId,
        req.body
      );
      return sendSuccess(res, {
        message: result.takesEffectTomorrow
          ? 'Task updated. Changes will take effect tomorrow.'
          : 'Task updated successfully.',
        data: result,
      });
    } catch (err) {
      return next(err);
    }
  },

  async remove(req, res, next) {
    try {
      const immediate = req.query.immediate === 'true';
      const result = await taskService.archiveTask(
        req.user.id,
        req.params.taskId,
        new Date(),
        { immediate }
      );
      return sendSuccess(res, {
        message: 'Task deleted successfully.',
        data: result,
      });
    } catch (err) {
      return next(err);
    }
  },
};
