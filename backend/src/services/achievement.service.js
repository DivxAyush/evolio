import { ACHIEVEMENT_STATUS, TASK_CATEGORIES } from '../constants/index.js';
import { Achievement } from '../models/Achievement.js';
import { DailyTask } from '../models/DailyTask.js';
import { TaskVersion } from '../models/TaskVersion.js';
import { planRepository, taskRepository } from '../repositories/plan.repository.js';
import { NotFoundError, ValidationError } from '../utils/errors.js';
import {
  addDaysToLocalDate,
  enumerateLocalDates,
  getMonthRange,
  getTodayLocalDate,
  isValidLocalDate,
} from '../utils/date.js';

export function computeAchievementStats(achievements) {
  let achievedDays = 0;
  let missedDays = 0;
  let currentStreak = 0;
  let bestStreak = 0;

  const sorted = [...achievements].sort((a, b) => a.localDate.localeCompare(b.localDate));

  for (const record of sorted) {
    if (record.status === ACHIEVEMENT_STATUS.ACHIEVED) {
      achievedDays += 1;
      currentStreak += 1;
      if (currentStreak > bestStreak) {
        bestStreak = currentStreak;
      }
    } else if (record.status === ACHIEVEMENT_STATUS.MISSED) {
      missedDays += 1;
      currentStreak = 0;
    }
  }

  const totalEvaluated = achievedDays + missedDays;
  const successRate = totalEvaluated > 0 ? Math.round((achievedDays / totalEvaluated) * 100) : 0;

  return {
    achievedDays,
    missedDays,
    totalEvaluated,
    successRate,
    currentStreak,
    bestStreak,
  };
}

export async function reconcilePlanAchievements(plan, now = new Date()) {
  const todayLocalDate = getTodayLocalDate(plan.timezone, now);
  const yesterday = addDaysToLocalDate(todayLocalDate, -1);
  const ceilingDate = yesterday < plan.endDate ? yesterday : plan.endDate;

  if (ceilingDate < plan.startDate) {
    return [];
  }

  const existingAchievements = await Achievement.find({
    userId: plan.userId,
    planId: plan._id,
    localDate: { $gte: plan.startDate, $lte: ceilingDate },
  })
    .select('localDate')
    .lean()
    .exec();

  const existingDates = new Set(existingAchievements.map((a) => a.localDate));
  const candidateDates = enumerateLocalDates(plan.startDate, ceilingDate).filter(
    (d) => !existingDates.has(d)
  );

  if (candidateDates.length === 0) {
    return [];
  }

  // Batch load versions and daily completions across candidate date range
  const minDate = candidateDates[0];
  const maxDate = candidateDates[candidateDates.length - 1];

  const [versions, dailyTasks] = await Promise.all([
    TaskVersion.find({
      userId: plan.userId,
      planId: plan._id,
      effectiveFromDate: { $lte: maxDate },
      $or: [{ effectiveToDate: null }, { effectiveToDate: { $gte: minDate } }],
    })
      .lean()
      .exec(),
    DailyTask.find({
      userId: plan.userId,
      planId: plan._id,
      localDate: { $gte: minDate, $lte: maxDate },
      isCompleted: true,
    })
      .select('taskId localDate')
      .lean()
      .exec(),
  ]);

  const completedByDate = new Map();
  for (const dt of dailyTasks) {
    if (!completedByDate.has(dt.localDate)) {
      completedByDate.set(dt.localDate, new Set());
    }
    completedByDate.get(dt.localDate).add(dt.taskId.toString());
  }

  const createdRecords = [];
  const pendingDocs = [];

  for (const localDate of candidateDates) {
    // Select unique applicable task versions for this localDate
    const applicableTaskIds = new Set();
    for (const v of versions) {
      if (
        v.effectiveFromDate <= localDate &&
        (v.effectiveToDate === null || v.effectiveToDate >= localDate)
      ) {
        applicableTaskIds.add(v.taskId.toString());
      }
    }

    const totalTasks = applicableTaskIds.size;
    if (totalTasks === 0) {
      // Zero applicable tasks remain neutral; do not create Achievement record.
      continue;
    }

    const completedSet = completedByDate.get(localDate) || new Set();
    let completedTasks = 0;
    for (const taskId of applicableTaskIds) {
      if (completedSet.has(taskId)) {
        completedTasks += 1;
      }
    }

    const missedTasks = totalTasks - completedTasks;
    const status =
      completedTasks === totalTasks
        ? ACHIEVEMENT_STATUS.ACHIEVED
        : ACHIEVEMENT_STATUS.MISSED;

    pendingDocs.push({
      userId: plan.userId,
      planId: plan._id,
      localDate,
      totalTasks,
      completedTasks,
      missedTasks,
      status,
      evaluatedAt: now,
    });
  }

  if (pendingDocs.length > 0) {
    await Promise.all(
      pendingDocs.map(async (doc) => {
        try {
          await Achievement.updateOne(
            { userId: doc.userId, planId: doc.planId, localDate: doc.localDate },
            { $setOnInsert: doc },
            { upsert: true }
          );
          createdRecords.push({
            localDate: doc.localDate,
            status: doc.status,
            totalTasks: doc.totalTasks,
            completedTasks: doc.completedTasks,
            missedTasks: doc.missedTasks,
          });
        } catch (err) {
          if (err?.code !== 11000) {
            throw err;
          }
        }
      })
    );
    createdRecords.sort((a, b) => a.localDate.localeCompare(b.localDate));
  }

  return createdRecords;
}

async function resolveTargetPlan(userId, planId) {
  if (planId) {
    const plan = await planRepository.findByIdAndUser(planId, userId);
    if (plan) return plan;
  }

  const plans = await planRepository.findAllByUser(userId);
  const nonArchived = plans.filter((p) => !p.archivedAt);
  if (nonArchived.length === 0) {
    return planRepository.ensurePersonalPlan(userId);
  }

  const personal = nonArchived.find((p) => p.isPersonalRoutine);
  if (personal) return personal;

  // Prefer currently active plan
  for (const plan of nonArchived) {
    const today = getTodayLocalDate(plan.timezone);
    if (today >= plan.startDate && today <= plan.endDate) {
      return plan;
    }
  }
  return nonArchived[0];
}

export const achievementService = {
  async getSummary(userId, { planId } = {}, now = new Date()) {
    const plan = await resolveTargetPlan(userId, planId);
    if (!plan) {
      return {
        plan: null,
        summary: {
          achievedDays: 0,
          missedDays: 0,
          totalEvaluated: 0,
          successRate: 0,
          currentStreak: 0,
          bestStreak: 0,
        },
      };
    }

    await reconcilePlanAchievements(plan, now);
    const achievements = await taskRepository.findAchievementsForPlan(plan._id, userId);
    const summary = computeAchievementStats(achievements);

    return {
      plan: {
        id: plan._id.toString(),
        name: plan.name,
        startDate: plan.startDate,
        endDate: plan.endDate,
        durationDays: plan.durationDays,
        timezone: plan.timezone,
      },
      summary,
    };
  },

  async getCalendar(userId, { planId, year, month }, now = new Date()) {
    const plan = await resolveTargetPlan(userId, planId);
    const { startDate, endDate, daysInMonth } = getMonthRange(year, month);

    if (!plan) {
      const days = enumerateLocalDates(startDate, endDate).map((d) => ({
        localDate: d,
        status: 'NEUTRAL',
        isToday: false,
        isFuture: false,
        inPlanRange: false,
        totalTasks: 0,
        completedTasks: 0,
        missedTasks: 0,
      }));
      return {
        plan: null,
        year,
        month,
        summary: computeAchievementStats([]),
        days,
      };
    }

    await reconcilePlanAchievements(plan, now);
    const todayLocalDate = getTodayLocalDate(plan.timezone, now);

    const [allAchievements, monthAchievements] = await Promise.all([
      taskRepository.findAchievementsForPlan(plan._id, userId),
      taskRepository.findAchievementsInRange(plan._id, userId, startDate, endDate),
    ]);

    const byDate = new Map(monthAchievements.map((a) => [a.localDate, a]));
    const summary = computeAchievementStats(allAchievements);

    const days = enumerateLocalDates(startDate, endDate).map((localDate) => {
      const isToday = localDate === todayLocalDate;
      const isFuture = localDate > todayLocalDate;
      const inPlanRange = localDate >= plan.startDate && localDate <= plan.endDate;
      const record = byDate.get(localDate);

      // Current and future dates strictly remain NEUTRAL
      const status =
        !isToday && !isFuture && record ? record.status : 'NEUTRAL';

      return {
        localDate,
        status,
        isToday,
        isFuture,
        inPlanRange,
        totalTasks: !isToday && !isFuture && record ? record.totalTasks : 0,
        completedTasks: !isToday && !isFuture && record ? record.completedTasks : 0,
        missedTasks: !isToday && !isFuture && record ? record.missedTasks : 0,
      };
    });

    return {
      plan: {
        id: plan._id.toString(),
        name: plan.name,
        startDate: plan.startDate,
        endDate: plan.endDate,
        durationDays: plan.durationDays,
        timezone: plan.timezone,
      },
      year,
      month,
      daysInMonth,
      todayLocalDate,
      summary,
      days,
    };
  },

  async getDayDetails(userId, localDate, { planId } = {}, now = new Date()) {
    if (!isValidLocalDate(localDate)) {
      throw new ValidationError('Invalid date.', [
        { field: 'date', message: 'Expected YYYY-MM-DD date format.' },
      ]);
    }

    const plan = await resolveTargetPlan(userId, planId);
    if (!plan) {
      throw new NotFoundError('Plan not found.');
    }

    await reconcilePlanAchievements(plan, now);
    const todayLocalDate = getTodayLocalDate(plan.timezone, now);
    const isFinalized =
      localDate < todayLocalDate &&
      localDate >= plan.startDate &&
      localDate <= plan.endDate;

    const [achievement, applicableVersions, dailyTasks] = await Promise.all([
      taskRepository.findAchievementForDay(plan._id, userId, localDate),
      taskRepository.findApplicableVersionsForDate(plan._id, userId, localDate),
      taskRepository.findDailyTasksForDate(plan._id, userId, localDate),
    ]);

    const dailyByTaskId = new Map(dailyTasks.map((dt) => [dt.taskId.toString(), dt]));

    // Deduplicate versions by taskId just in case
    const versionByTaskId = new Map();
    for (const v of applicableVersions) {
      versionByTaskId.set(v.taskId.toString(), v);
    }

    const items = [];
    for (const [taskId, version] of versionByTaskId.entries()) {
      const dt = dailyByTaskId.get(taskId);
      const snapshot = dt?.taskSnapshot || {
        name: version.name,
        tag: version.tag,
        description: version.description,
        mediaId: version.mediaId,
        category: version.category,
        nutrition: version.nutrition,
      };
      items.push({
        taskId,
        name: snapshot.name,
        tag: snapshot.tag || '',
        description: snapshot.description || '',
        category: snapshot.category,
        mediaId: snapshot.mediaId ? snapshot.mediaId.toString() : null,
        mediaContentPath: snapshot.mediaId
          ? `/api/v1/media/${snapshot.mediaId.toString()}/content`
          : null,
        nutrition:
          snapshot.category === TASK_CATEGORIES.FOOD ? snapshot.nutrition : null,
        isCompleted: Boolean(dt?.isCompleted),
        completedAt: dt?.completedAt || null,
      });
    }

    const foodTasks = items.filter((i) => i.category === TASK_CATEGORIES.FOOD);
    const habitTasks = items.filter((i) => i.category === TASK_CATEGORIES.DAILY_HABIT);

    return {
      localDate,
      plan: {
        id: plan._id.toString(),
        name: plan.name,
      },
      isFinalized,
      status: isFinalized && achievement ? achievement.status : 'NEUTRAL',
      totalTasks: items.length,
      completedTasks: items.filter((i) => i.isCompleted).length,
      missedTasks: items.filter((i) => !i.isCompleted).length,
      foodTasks,
      habitTasks,
    };
  },
};
