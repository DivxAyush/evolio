import { TASK_CATEGORIES } from '../constants/index.js';
import { Task } from '../models/Task.js';
import { TaskVersion } from '../models/TaskVersion.js';
import { DailyTask } from '../models/DailyTask.js';
import { planRepository, taskRepository } from '../repositories/plan.repository.js';
import {
  ConflictError,
  NotFoundError,
  ValidationError,
} from '../utils/errors.js';
import { addDaysToLocalDate, getTodayLocalDate } from '../utils/date.js';
import { mediaService } from './media.service.js';

function sanitizeNutrition(category, nutrition) {
  if (category !== TASK_CATEGORIES.FOOD || !nutrition) {
    return null;
  }
  return {
    calories: nutrition.calories ?? null,
    proteinGrams: nutrition.proteinGrams ?? null,
    carbsGrams: nutrition.carbsGrams ?? null,
    fatGrams: nutrition.fatGrams ?? null,
    isEstimated: Boolean(nutrition.isEstimated),
    source: nutrition.source || 'MANUAL',
  };
}

export function serializeTaskWithVersion(task, version, { pendingFutureVersion = null } = {}) {
  const mediaId = version.mediaId ? version.mediaId.toString() : null;
  return {
    id: task._id.toString(),
    planId: task.planId.toString(),
    currentVersion: task.currentVersion,
    version: version.version,
    name: version.name,
    tag: version.tag || '',
    description: version.description || '',
    category: version.category,
    mediaId,
    mediaContentPath: mediaId ? `/api/v1/media/${mediaId}/content` : null,
    nutrition: version.category === TASK_CATEGORIES.FOOD ? version.nutrition : null,
    reminderEnabled: task.reminderEnabled,
    reminderTime: task.reminderEnabled ? task.reminderTime : null,
    effectiveFromDate: version.effectiveFromDate,
    effectiveToDate: version.effectiveToDate,
    archivedAt: task.archivedAt,
    archivedEffectiveDate: task.archivedEffectiveDate,
    hasPendingEdit: Boolean(pendingFutureVersion),
    pendingEffectiveFromDate: pendingFutureVersion?.effectiveFromDate || null,
    createdAt: task.createdAt,
    updatedAt: task.updatedAt,
  };
}

export const taskService = {
  async listUserTasks(userId, userTimezone = 'Asia/Kolkata', now = new Date()) {
    const plan = await planRepository.ensurePersonalPlan(userId, userTimezone, now);
    return this.listPlanTasks(userId, plan._id.toString(), now);
  },

  async createDirectTask(userId, userTimezone = 'Asia/Kolkata', payload, now = new Date()) {
    const plan = await planRepository.ensurePersonalPlan(userId, userTimezone, now);
    return this.createTask(userId, plan._id.toString(), payload, now);
  },

  async createTask(userId, planId, payload, now = new Date()) {
    const plan = await planRepository.findByIdAndUser(planId, userId);
    if (!plan || plan.archivedAt) {
      throw new NotFoundError('Plan not found.');
    }

    const todayLocalDate = getTodayLocalDate(plan.timezone, now);
    if (todayLocalDate > plan.endDate) {
      throw new ConflictError('Cannot add tasks to a completed plan.', 'PLAN_COMPLETED');
    }

    if (payload.mediaId) {
      await mediaService.assertMediaOwnership(payload.mediaId, userId);
    }

    const effectiveFromDate =
      todayLocalDate < plan.startDate ? plan.startDate : todayLocalDate;

    const reminderEnabled = Boolean(payload.reminderEnabled);
    const reminderTime = reminderEnabled ? payload.reminderTime : null;

    const task = await taskRepository.createTask({
      userId,
      planId: plan._id,
      currentVersion: 1,
      reminderEnabled,
      reminderTime,
    });

    const version = await taskRepository.createVersion({
      taskId: task._id,
      userId,
      planId: plan._id,
      version: 1,
      name: payload.name.trim(),
      tag: payload.tag?.trim() || '',
      description: payload.description?.trim() || '',
      mediaId: payload.mediaId || null,
      category: payload.category,
      nutrition: sanitizeNutrition(payload.category, payload.nutrition),
      effectiveFromDate,
      effectiveToDate: null,
    });

    return serializeTaskWithVersion(task, version);
  },

  async listPlanTasks(userId, planId, now = new Date()) {
    const plan = await planRepository.findByIdAndUser(planId, userId);
    if (!plan) throw new NotFoundError('Plan not found.');

    const todayLocalDate = getTodayLocalDate(plan.timezone, now);
    const [tasks, versions] = await Promise.all([
      taskRepository.findTasksByPlan(plan._id, userId),
      taskRepository.findCurrentVersionsByPlan(plan._id, userId),
    ]);

    const versionsByTask = new Map();
    for (const v of versions) {
      const tid = v.taskId.toString();
      if (!versionsByTask.has(tid)) versionsByTask.set(tid, []);
      versionsByTask.get(tid).push(v);
    }

    const items = [];
    for (const task of tasks) {
      if (task.archivedAt) continue;
      const list = versionsByTask.get(task._id.toString()) || [];
      if (list.length === 0) continue;

      // Latest version for display in Plan Details (or active today + pending future badge)
      const activeToday = list.find(
        (v) =>
          v.effectiveFromDate <= todayLocalDate &&
          (v.effectiveToDate === null || v.effectiveToDate >= todayLocalDate)
      );
      const pendingFuture = list.find((v) => v.effectiveFromDate > todayLocalDate);
      const primaryVersion = pendingFuture || activeToday || list[0];

      items.push(
        serializeTaskWithVersion(task, primaryVersion, {
          pendingFutureVersion:
            pendingFuture && activeToday ? pendingFuture : null,
        })
      );
    }

    return items;
  },

  async getTaskDetails(userId, taskId, now = new Date()) {
    const task = await taskRepository.findTaskByIdAndUser(taskId, userId);
    if (!task) throw new NotFoundError('Task not found.');

    const plan = await planRepository.findByIdAndUser(task.planId, userId);
    if (!plan) throw new NotFoundError('Plan not found.');

    const todayLocalDate = getTodayLocalDate(plan.timezone, now);
    const versions = await TaskVersion.find({ taskId: task._id, userId })
      .sort({ version: -1 })
      .exec();

    const activeToday = versions.find(
      (v) =>
        v.effectiveFromDate <= todayLocalDate &&
        (v.effectiveToDate === null || v.effectiveToDate >= todayLocalDate)
    );
    const pendingFuture = versions.find((v) => v.effectiveFromDate > todayLocalDate);
    const displayVersion = activeToday || pendingFuture || versions[0];

    if (!displayVersion) {
      throw new NotFoundError('Task version not found.');
    }

    return serializeTaskWithVersion(task, displayVersion, {
      pendingFutureVersion: pendingFuture && activeToday ? pendingFuture : null,
    });
  },

  async updateTask(userId, taskId, payload, now = new Date()) {
    const task = await taskRepository.findTaskByIdAndUser(taskId, userId);
    if (!task || task.archivedAt) {
      throw new NotFoundError('Task not found.');
    }

    const plan = await planRepository.findByIdAndUser(task.planId, userId);
    if (!plan || plan.archivedAt) {
      throw new NotFoundError('Plan not found.');
    }

    const todayLocalDate = getTodayLocalDate(plan.timezone, now);
    const latestVersion = await taskRepository.findLatestVersion(task._id, userId);
    if (!latestVersion) {
      throw new NotFoundError('Task version not found.');
    }

    const reminderFieldsProvided =
      payload.reminderEnabled !== undefined || payload.reminderTime !== undefined;
    const contentFieldsProvided =
      payload.name !== undefined ||
      payload.tag !== undefined ||
      payload.description !== undefined ||
      payload.category !== undefined ||
      payload.mediaId !== undefined ||
      payload.nutrition !== undefined;

    if (reminderFieldsProvided) {
      const nextEnabled =
        payload.reminderEnabled !== undefined
          ? payload.reminderEnabled
          : task.reminderEnabled;
      const nextTime =
        payload.reminderTime !== undefined
          ? payload.reminderTime
          : task.reminderTime;

      if (nextEnabled && !nextTime) {
        throw new ValidationError('Reminder time is required.', [
          {
            field: 'reminderTime',
            message: 'Reminder time is required when daily reminder is enabled.',
          },
        ]);
      }

      task.reminderEnabled = nextEnabled;
      task.reminderTime = nextEnabled ? nextTime : null;
      await task.save();
    }

    if (!contentFieldsProvided) {
      return {
        task: serializeTaskWithVersion(task, latestVersion),
        takesEffectTomorrow: false,
        effectiveFromDate: latestVersion.effectiveFromDate,
      };
    }

    const nextCategory = payload.category ?? latestVersion.category;
    const nextMediaId =
      payload.mediaId !== undefined ? payload.mediaId : latestVersion.mediaId;

    if (payload.mediaId) {
      await mediaService.assertMediaOwnership(payload.mediaId, userId);
    }

    const nextContent = {
      name: payload.name !== undefined ? payload.name.trim() : latestVersion.name,
      tag: payload.tag !== undefined ? payload.tag.trim() : latestVersion.tag,
      description:
        payload.description !== undefined
          ? payload.description.trim()
          : latestVersion.description,
      mediaId: nextMediaId,
      category: nextCategory,
      nutrition: sanitizeNutrition(
        nextCategory,
        payload.nutrition !== undefined
          ? payload.nutrition
          : nextCategory === TASK_CATEGORIES.FOOD
            ? latestVersion.nutrition
            : null
      ),
    };

    // If plan hasn't started yet, edit version 1 directly
    if (todayLocalDate < plan.startDate) {
      latestVersion.name = nextContent.name;
      latestVersion.tag = nextContent.tag;
      latestVersion.description = nextContent.description;
      latestVersion.mediaId = nextContent.mediaId;
      latestVersion.category = nextContent.category;
      latestVersion.nutrition = nextContent.nutrition;
      await latestVersion.save();

      return {
        task: serializeTaskWithVersion(task, latestVersion),
        takesEffectTomorrow: false,
        effectiveFromDate: latestVersion.effectiveFromDate,
      };
    }

    // Plan is already active or completed
    const tomorrowLocalDate = addDaysToLocalDate(todayLocalDate, 1);
    if (tomorrowLocalDate > plan.endDate) {
      throw new ConflictError(
        'Task content edits take effect on the next calendar date, which is after this plan ends.',
        'PLAN_ENDING_TODAY'
      );
    }

    // If a pending future version starting tomorrow already exists, update it in place
    if (latestVersion.effectiveFromDate === tomorrowLocalDate) {
      latestVersion.name = nextContent.name;
      latestVersion.tag = nextContent.tag;
      latestVersion.description = nextContent.description;
      latestVersion.mediaId = nextContent.mediaId;
      latestVersion.category = nextContent.category;
      latestVersion.nutrition = nextContent.nutrition;
      await latestVersion.save();

      return {
        task: serializeTaskWithVersion(task, latestVersion),
        takesEffectTomorrow: true,
        effectiveFromDate: tomorrowLocalDate,
      };
    }

    // Close currently active version at end of today and create tomorrow's version
    latestVersion.effectiveToDate = todayLocalDate;
    await latestVersion.save();

    const nextVersionNumber = task.currentVersion + 1;
    task.currentVersion = nextVersionNumber;
    await task.save();

    const newVersion = await taskRepository.createVersion({
      taskId: task._id,
      userId,
      planId: plan._id,
      version: nextVersionNumber,
      ...nextContent,
      effectiveFromDate: tomorrowLocalDate,
      effectiveToDate: null,
    });

    return {
      task: serializeTaskWithVersion(task, newVersion),
      takesEffectTomorrow: true,
      effectiveFromDate: tomorrowLocalDate,
    };
  },

  async archiveTask(userId, taskId, now = new Date(), { immediate = false } = {}) {
    const task = await taskRepository.findTaskByIdAndUser(taskId, userId);
    if (!task) throw new NotFoundError('Task not found.');
    if (task.archivedAt) {
      return {
        id: task._id.toString(),
        archived: true,
        archivedEffectiveDate: task.archivedEffectiveDate,
      };
    }

    const plan = await planRepository.findByIdAndUser(task.planId, userId);
    if (!plan) throw new NotFoundError('Plan not found.');

    const todayLocalDate = getTodayLocalDate(plan.timezone, now);

    if (todayLocalDate < plan.startDate) {
      // Plan hasn't started: ensure zero dates remain applicable
      const preStartDate = addDaysToLocalDate(plan.startDate, -1);
      await TaskVersion.updateMany(
        { taskId: task._id, userId },
        { $set: { effectiveToDate: preStartDate } }
      );
      task.archivedAt = now;
      task.archivedEffectiveDate = plan.startDate;
      task.reminderEnabled = false;
      await task.save();
    } else if (immediate) {
      // Immediate deletion removes task from today forward while preserving yesterday and prior days
      const yesterdayLocalDate = addDaysToLocalDate(todayLocalDate, -1);
      await TaskVersion.deleteMany({
        taskId: task._id,
        userId,
        effectiveFromDate: { $gte: todayLocalDate },
      });
      await TaskVersion.updateMany(
        {
          taskId: task._id,
          userId,
          effectiveFromDate: { $lt: todayLocalDate },
          $or: [
            { effectiveToDate: null },
            { effectiveToDate: { $gte: todayLocalDate } },
          ],
        },
        { $set: { effectiveToDate: yesterdayLocalDate } }
      );
      await DailyTask.deleteMany({
        taskId: task._id,
        userId,
        localDate: todayLocalDate,
      });
      task.archivedAt = now;
      task.archivedEffectiveDate = todayLocalDate;
      task.reminderEnabled = false;
      await task.save();
    } else {
      // Plan has started: keep today's requirement intact; take effect tomorrow
      const tomorrowLocalDate = addDaysToLocalDate(todayLocalDate, 1);
      await TaskVersion.deleteMany({
        taskId: task._id,
        userId,
        effectiveFromDate: { $gt: todayLocalDate },
      });
      await TaskVersion.updateMany(
        {
          taskId: task._id,
          userId,
          effectiveFromDate: { $lte: todayLocalDate },
          $or: [
            { effectiveToDate: null },
            { effectiveToDate: { $gt: todayLocalDate } },
          ],
        },
        { $set: { effectiveToDate: todayLocalDate } }
      );
      task.archivedAt = now;
      task.archivedEffectiveDate = tomorrowLocalDate;
      task.reminderEnabled = false;
      await task.save();
    }

    return {
      id: task._id.toString(),
      archived: true,
      archivedEffectiveDate: task.archivedEffectiveDate,
    };
  },
};
