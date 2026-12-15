import { DateTime } from 'luxon';
import { TASK_CATEGORIES } from '../constants/index.js';
import { Achievement } from '../models/Achievement.js';
import { DailyTask } from '../models/DailyTask.js';
import { planRepository, taskRepository } from '../repositories/plan.repository.js';
import {
  ForbiddenError,
  NotFoundError,
  ValidationError,
} from '../utils/errors.js';
import {
  addDaysToLocalDate,
  computeCurrentPlanDay,
  derivePlanStatus,
  enumerateLocalDates,
  getTodayLocalDate,
  isValidLocalDate,
} from '../utils/date.js';
import { reconcilePlanAchievements } from './achievement.service.js';

async function resolveSelectedPlan(userId, planId, userTimezone, now) {
  const allPlans = (await planRepository.findAllByUser(userId)).filter(
    (p) => !p.archivedAt
  );

  if (planId) {
    const match = allPlans.find((p) => p._id.toString() === planId);
    if (!match) throw new NotFoundError('Plan not found.');
    return { selectedPlan: match, availablePlans: allPlans };
  }

  // Pick first active plan, otherwise upcoming, otherwise most recent
  const active = allPlans.find((p) => {
    const today = getTodayLocalDate(p.timezone || userTimezone, now);
    return today >= p.startDate && today <= p.endDate;
  });

  if (active) {
    return { selectedPlan: active, availablePlans: allPlans };
  }

  const upcoming = allPlans.find((p) => {
    const today = getTodayLocalDate(p.timezone || userTimezone, now);
    return today < p.startDate;
  });

  return {
    selectedPlan: upcoming || allPlans[0] || null,
    availablePlans: allPlans,
  };
}

async function buildWeeklyStrip(plan, todayLocalDate) {
  const dt = DateTime.fromISO(todayLocalDate, { zone: 'UTC' });
  // Monday (weekday 1) to Sunday (weekday 7)
  const monday = dt.minus({ days: dt.weekday - 1 }).toISODate();
  const sunday = addDaysToLocalDate(monday, 6);
  const weekDates = enumerateLocalDates(monday, sunday);

  const achievements = await Achievement.find({
    userId: plan.userId,
    planId: plan._id,
    localDate: { $gte: monday, $lte: sunday },
  })
    .lean()
    .exec();

  const statusMap = new Map(achievements.map((a) => [a.localDate, a.status]));

  return weekDates.map((localDate) => {
    const dayDt = DateTime.fromISO(localDate, { zone: 'UTC' });
    const isToday = localDate === todayLocalDate;
    const isFuture = localDate > todayLocalDate;
    const status =
      !isToday && !isFuture && statusMap.has(localDate)
        ? statusMap.get(localDate)
        : 'NEUTRAL';

    return {
      localDate,
      weekdayShort: dayDt.toFormat('ccccc'),
      dayNumber: dayDt.day,
      status,
      isToday,
      isFuture,
    };
  });
}

function buildDailyTaskDto(task, version, dailyRecord) {
  const snapshot = dailyRecord?.taskSnapshot || {
    name: version.name,
    tag: version.tag || '',
    description: version.description || '',
    mediaId: version.mediaId || null,
    category: version.category,
    nutrition: version.category === TASK_CATEGORIES.FOOD ? version.nutrition : null,
    reminderEnabled: task.reminderEnabled,
    reminderTime: task.reminderEnabled ? task.reminderTime : null,
  };

  const mediaId = snapshot.mediaId ? snapshot.mediaId.toString() : null;

  return {
    taskId: task._id.toString(),
    planId: task.planId.toString(),
    taskVersion: dailyRecord?.taskVersion ?? version.version,
    name: snapshot.name,
    tag: snapshot.tag || '',
    description: snapshot.description || '',
    category: snapshot.category,
    mediaId,
    mediaContentPath: mediaId ? `/api/v1/media/${mediaId}/content` : null,
    nutrition:
      snapshot.category === TASK_CATEGORIES.FOOD ? snapshot.nutrition : null,
    reminderEnabled: Boolean(task.reminderEnabled),
    reminderTime: task.reminderEnabled ? task.reminderTime : null,
    isCompleted: Boolean(dailyRecord?.isCompleted),
    completedAt: dailyRecord?.completedAt || null,
  };
}

export const dailyService = {
  async getDailyView(userId, userTimezone, { date = null, planId = null } = {}, now = new Date()) {
    if (date !== null && !isValidLocalDate(date)) {
      throw new ValidationError('Invalid date.', [
        { field: 'date', message: 'Expected YYYY-MM-DD date format.' },
      ]);
    }

    const { selectedPlan, availablePlans } = await resolveSelectedPlan(
      userId,
      planId,
      userTimezone,
      now
    );

    if (!selectedPlan) {
      return {
        plan: null,
        availablePlans: [],
        localDate: date || getTodayLocalDate(userTimezone, now),
        isToday: true,
        weeklyStrip: [],
        progress: {
          totalTasks: 0,
          completedTasks: 0,
          remainingTasks: 0,
          completionPercentage: 0,
          foodTotal: 0,
          foodCompleted: 0,
          habitTotal: 0,
          habitCompleted: 0,
        },
        tasks: [],
      };
    }

    await reconcilePlanAchievements(selectedPlan, now);

    const todayLocalDate = getTodayLocalDate(selectedPlan.timezone, now);
    const targetDate = date || todayLocalDate;
    const isToday = targetDate === todayLocalDate;
    const inRange =
      targetDate >= selectedPlan.startDate && targetDate <= selectedPlan.endDate;

    const [tasks, versions, dailyRecords, weeklyStrip] = await Promise.all([
      taskRepository.findTasksByPlan(selectedPlan._id, userId),
      inRange
        ? taskRepository.findApplicableVersionsForDate(
            selectedPlan._id,
            userId,
            targetDate
          )
        : Promise.resolve([]),
      inRange
        ? taskRepository.findDailyTasksForDate(
            selectedPlan._id,
            userId,
            targetDate
          )
        : Promise.resolve([]),
      buildWeeklyStrip(selectedPlan, todayLocalDate),
    ]);

    const taskById = new Map(tasks.map((t) => [t._id.toString(), t]));
    const dailyByTaskId = new Map(dailyRecords.map((d) => [d.taskId.toString(), d]));
    const versionByTaskId = new Map();
    for (const v of versions) {
      versionByTaskId.set(v.taskId.toString(), v);
    }

    const mergedTasks = [];
    for (const [taskId, version] of versionByTaskId.entries()) {
      const task = taskById.get(taskId);
      if (!task) continue;
      mergedTasks.push(
        buildDailyTaskDto(task, version, dailyByTaskId.get(taskId))
      );
    }

    const totalTasks = mergedTasks.length;
    const completedTasks = mergedTasks.filter((t) => t.isCompleted).length;
    const foodTasks = mergedTasks.filter((t) => t.category === TASK_CATEGORIES.FOOD);
    const habitTasks = mergedTasks.filter(
      (t) => t.category === TASK_CATEGORIES.DAILY_HABIT
    );

    return {
      plan: {
        id: selectedPlan._id.toString(),
        name: selectedPlan.name,
        description: selectedPlan.description,
        durationDays: selectedPlan.durationDays,
        startDate: selectedPlan.startDate,
        endDate: selectedPlan.endDate,
        timezone: selectedPlan.timezone,
        status: derivePlanStatus(selectedPlan, todayLocalDate),
        currentDay: computeCurrentPlanDay(selectedPlan, todayLocalDate),
      },
      availablePlans: availablePlans.map((p) => ({
        id: p._id.toString(),
        name: p.name,
        status: derivePlanStatus(p, getTodayLocalDate(p.timezone, now)),
      })),
      localDate: targetDate,
      todayLocalDate,
      isToday,
      weeklyStrip,
      progress: {
        totalTasks,
        completedTasks,
        remainingTasks: totalTasks - completedTasks,
        completionPercentage:
          totalTasks > 0 ? Math.round((completedTasks / totalTasks) * 100) : 0,
        foodTotal: foodTasks.length,
        foodCompleted: foodTasks.filter((t) => t.isCompleted).length,
        habitTotal: habitTasks.length,
        habitCompleted: habitTasks.filter((t) => t.isCompleted).length,
      },
      tasks: mergedTasks,
    };
  },

  async setTaskCompletion(
    userId,
    localDate,
    taskId,
    { isCompleted },
    now = new Date()
  ) {
    if (!isValidLocalDate(localDate)) {
      throw new ValidationError('Invalid date.', [
        { field: 'date', message: 'Expected YYYY-MM-DD date format.' },
      ]);
    }

    const task = await taskRepository.findTaskByIdAndUser(taskId, userId);
    if (!task) throw new NotFoundError('Task not found.');

    const plan = await planRepository.findByIdAndUser(task.planId, userId);
    if (!plan || plan.archivedAt) {
      throw new NotFoundError('Plan not found.');
    }

    const todayLocalDate = getTodayLocalDate(plan.timezone, now);
    if (localDate !== todayLocalDate) {
      throw new ForbiddenError(
        'Only tasks for the current calendar date can be updated.',
        'HISTORICAL_COMPLETION_LOCKED'
      );
    }

    if (localDate < plan.startDate || localDate > plan.endDate) {
      throw new ForbiddenError(
        'Task is outside the active plan dates.',
        'OUTSIDE_PLAN_DATES'
      );
    }

    const applicableVersions = await taskRepository.findApplicableVersionsForDate(
      plan._id,
      userId,
      localDate
    );
    const activeVersion = applicableVersions.find(
      (v) => v.taskId.toString() === taskId
    );
    if (!activeVersion) {
      throw new ForbiddenError(
        'This task is not scheduled for today.',
        'TASK_NOT_APPLICABLE_TODAY'
      );
    }

    const taskSnapshot = {
      name: activeVersion.name,
      tag: activeVersion.tag || '',
      description: activeVersion.description || '',
      mediaId: activeVersion.mediaId || null,
      category: activeVersion.category,
      nutrition:
        activeVersion.category === TASK_CATEGORIES.FOOD
          ? activeVersion.nutrition
          : null,
      reminderEnabled: task.reminderEnabled,
      reminderTime: task.reminderEnabled ? task.reminderTime : null,
    };

    const completedAt = isCompleted ? now : null;

    const record = await DailyTask.findOneAndUpdate(
      { userId, planId: plan._id, taskId: task._id, localDate },
      {
        $set: {
          taskVersion: activeVersion.version,
          isCompleted,
          completedAt,
          taskSnapshot,
        },
      },
      { upsert: true, new: true, setDefaultsOnInsert: true }
    ).exec();

    // Compute updated daily progress
    const dailyRecords = await taskRepository.findDailyTasksForDate(
      plan._id,
      userId,
      localDate
    );
    const completedIds = new Set(
      dailyRecords.filter((d) => d.isCompleted).map((d) => d.taskId.toString())
    );
    const totalTasks = applicableVersions.length;
    const completedTasks = applicableVersions.filter((v) =>
      completedIds.has(v.taskId.toString())
    ).length;

    return {
      task: buildDailyTaskDto(task, activeVersion, record),
      progress: {
        totalTasks,
        completedTasks,
        remainingTasks: totalTasks - completedTasks,
        completionPercentage:
          totalTasks > 0 ? Math.round((completedTasks / totalTasks) * 100) : 0,
      },
    };
  },
};
