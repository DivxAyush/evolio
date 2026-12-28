import { DateTime } from 'luxon';
import { ACHIEVEMENT_STATUS, TASK_CATEGORIES } from '../constants/index.js';
import { Achievement } from '../models/Achievement.js';
import { DailyTask } from '../models/DailyTask.js';
import { FoodLog } from '../models/FoodLog.js';
import { Run } from '../models/Run.js';
import { TaskVersion } from '../models/TaskVersion.js';
import { planRepository, taskRepository } from '../repositories/plan.repository.js';
import { userRepository } from '../repositories/user.repository.js';
import { calculateDailyNutritionTargets } from './nutrition.service.js';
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
import { runService } from './run.service.js';

async function resolveSelectedPlan(userId, planId, userTimezone, now) {
  if (planId) {
    const match = await planRepository.findByIdAndUser(planId, userId);
    if (match && !match.archivedAt) {
      return { selectedPlan: match, availablePlans: [match] };
    }
  }

  const allPlans = (await planRepository.findAllByUser(userId)).filter(
    (p) => !p.archivedAt
  );

  // Pick personal routine / first active plan, otherwise auto-provision one
  const active =
    allPlans.find((p) => p.isPersonalRoutine) ||
    allPlans.find((p) => {
      const today = getTodayLocalDate(p.timezone || userTimezone, now);
      return today >= p.startDate && today <= p.endDate;
    }) ||
    allPlans[0];

  if (active) {
    return { selectedPlan: active, availablePlans: allPlans };
  }

  const created = await planRepository.ensurePersonalPlan(
    userId,
    userTimezone,
    now
  );
  return {
    selectedPlan: created,
    availablePlans: [created],
  };
}

async function computeUnreadMissedAlerts(userId, planId, todayLocalDate, user) {
  const empty = {
    unreadCount: 0,
    latestMissedDate: null,
    totalMissedTasks: 0,
    days: [],
  };

  try {
    const readDate = user?.lastMissedAlertReadDate || null;
    const dateFilter = readDate
      ? { $gt: readDate, $lt: todayLocalDate }
      : { $lt: todayLocalDate };

    const missedAchievements = await Achievement.find({
      userId,
      planId,
      status: ACHIEVEMENT_STATUS.MISSED,
      localDate: dateFilter,
    })
      .sort({ localDate: -1 })
      .limit(30)
      .lean()
      .exec();

    if (!missedAchievements || missedAchievements.length === 0) {
      return empty;
    }

    const missedDates = missedAchievements.map((a) => a.localDate);
    const minDate = missedDates[missedDates.length - 1];
    const maxDate = missedDates[0];

    const [versions, completedDaily] = await Promise.all([
      TaskVersion.find({
        userId,
        planId,
        effectiveFromDate: { $lte: maxDate },
        $or: [{ effectiveToDate: null }, { effectiveToDate: { $gte: minDate } }],
      })
        .lean()
        .exec(),
      DailyTask.find({
        userId,
        planId,
        localDate: { $gte: minDate, $lte: maxDate },
        isCompleted: true,
      })
        .select('taskId localDate')
        .lean()
        .exec(),
    ]);

    const completedMap = new Map();
    for (const dt of completedDaily) {
      if (!completedMap.has(dt.localDate)) {
        completedMap.set(dt.localDate, new Set());
      }
      completedMap.get(dt.localDate).add(dt.taskId.toString());
    }

    const days = [];
    let totalMissedTasks = 0;

    for (const localDate of missedDates) {
      const completedSet = completedMap.get(localDate) || new Set();
      const seenTaskIds = new Set();
      const missedTasks = [];

      for (const v of versions) {
        const tid = v.taskId.toString();
        if (
          v.effectiveFromDate <= localDate &&
          (v.effectiveToDate === null || v.effectiveToDate >= localDate) &&
          !seenTaskIds.has(tid)
        ) {
          seenTaskIds.add(tid);
          if (!completedSet.has(tid)) {
            missedTasks.push({
              taskId: tid,
              name: v.name,
              tag: v.tag || '',
              category: v.category,
            });
          }
        }
      }

      if (missedTasks.length > 0) {
        totalMissedTasks += missedTasks.length;
        days.push({ localDate, missedTasks });
      }
    }

    if (days.length === 0) return empty;

    return {
      unreadCount: days.length,
      latestMissedDate: days[0].localDate,
      totalMissedTasks,
      days,
    };
  } catch {
    return empty;
  }
}

async function computeQuickNutritionSummary(userId, targetDate, user) {
  try {
    const targets = calculateDailyNutritionTargets(user);
    const [completedFoodTasks, extraLogs] = await Promise.all([
      DailyTask.find({
        userId,
        localDate: targetDate,
        isCompleted: true,
        'taskSnapshot.category': TASK_CATEGORIES.FOOD,
      })
        .select('taskSnapshot.nutrition')
        .lean()
        .exec(),
      FoodLog.find({ userId, localDate: targetDate })
        .select('calories proteinGrams carbsGrams fatGrams')
        .lean()
        .exec(),
    ]);

    let calories = 0;
    let proteinGrams = 0;
    for (const dt of completedFoodTasks) {
      const n = dt.taskSnapshot?.nutrition || {};
      calories += Number(n.calories) || 0;
      proteinGrams += Number(n.proteinGrams) || 0;
    }
    for (const log of extraLogs) {
      calories += Number(log.calories) || 0;
      proteinGrams += Number(log.proteinGrams) || 0;
    }

    return {
      configured: targets.configured,
      calories: Math.round(calories),
      proteinGrams: Math.round(proteinGrams * 10) / 10,
      targetCalories: targets.targetCalories,
      targetProteinGrams: targets.targetProteinGrams,
      fitnessGoal: targets.fitnessGoal,
    };
  } catch {
    return {
      configured: false,
      calories: 0,
      proteinGrams: 0,
      targetCalories: 2000,
      targetProteinGrams: 100,
      fitnessGoal: null,
    };
  }
}

async function buildWeeklyStrip(plan, todayLocalDate) {
  const dt = DateTime.fromISO(todayLocalDate, { zone: 'UTC' });
  // Monday (weekday 1) to Sunday (weekday 7)
  const monday = dt.minus({ days: dt.weekday - 1 }).toISODate();
  const sunday = addDaysToLocalDate(monday, 6);
  const weekDates = enumerateLocalDates(monday, sunday);

  const [achievements, runs] = await Promise.all([
    Achievement.find({
      userId: plan.userId,
      planId: plan._id,
      localDate: { $gte: monday, $lte: sunday },
    })
      .lean()
      .exec(),
    Run.find({
      userId: plan.userId,
      localDate: { $gte: monday, $lte: sunday },
    })
      .select('localDate distanceMeters')
      .lean()
      .exec()
      .catch(() => []),
  ]);

  const statusMap = new Map(achievements.map((a) => [a.localDate, a.status]));
  const runDistanceMap = new Map();
  for (const r of runs || []) {
    runDistanceMap.set(
      r.localDate,
      (runDistanceMap.get(r.localDate) || 0) + (Number(r.distanceMeters) || 0)
    );
  }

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
      runDistanceMeters: Math.round(runDistanceMap.get(localDate) || 0),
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
      const targetDate = date || getTodayLocalDate(userTimezone, now);
      const runSummary = await runService.getDashboardRunSummary(
        userId,
        userTimezone,
        targetDate,
        now
      );
      return {
        plan: null,
        availablePlans: [],
        localDate: targetDate,
        isToday: true,
        weeklyStrip: [],
        runSummary,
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

    const [tasks, versions, dailyRecords, weeklyStrip, user] = await Promise.all([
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
      userRepository.findById(userId).catch(() => null),
    ]);

    const [missedAlerts, nutritionSummary, runSummary] = await Promise.all([
      computeUnreadMissedAlerts(userId, selectedPlan._id, todayLocalDate, user),
      computeQuickNutritionSummary(userId, targetDate, user),
      runService.getDashboardRunSummary(userId, selectedPlan.timezone, targetDate, now),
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
      missedAlerts,
      nutritionSummary,
      runSummary,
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

  async markMissedAlertsRead(userId, userTimezone, { upToDate = null } = {}, now = new Date()) {
    const user = await userRepository.findById(userId);
    if (!user) throw new NotFoundError('User not found.');

    const tz = user.timezone || userTimezone;
    const todayLocalDate = getTodayLocalDate(tz, now);
    const yesterday = addDaysToLocalDate(todayLocalDate, -1);

    let targetReadDate = yesterday;
    if (upToDate && isValidLocalDate(upToDate) && upToDate < todayLocalDate) {
      targetReadDate = upToDate;
    }

    if (
      !user.lastMissedAlertReadDate ||
      targetReadDate > user.lastMissedAlertReadDate
    ) {
      await userRepository.updateById(userId, {
        $set: { lastMissedAlertReadDate: targetReadDate },
      });
    }

    return {
      lastMissedAlertReadDate:
        user.lastMissedAlertReadDate &&
        user.lastMissedAlertReadDate > targetReadDate
          ? user.lastMissedAlertReadDate
          : targetReadDate,
    };
  },
};
