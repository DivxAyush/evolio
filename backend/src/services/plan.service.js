import { Achievement } from '../models/Achievement.js';
import { DailyTask } from '../models/DailyTask.js';
import { Task } from '../models/Task.js';
import { planRepository, taskRepository } from '../repositories/plan.repository.js';
import {
  ConflictError,
  NotFoundError,
  ValidationError,
} from '../utils/errors.js';
import {
  addDaysToLocalDate,
  calculateInclusiveEndDate,
  computeCurrentPlanDay,
  derivePlanStatus,
  getTodayLocalDate,
} from '../utils/date.js';
import { computeAchievementStats, reconcilePlanAchievements } from './achievement.service.js';
import { mediaService } from './media.service.js';

function serializePlan(plan, { taskCount = 0, achievedDays = 0, missedDays = 0, currentStreak = 0, now = new Date() } = {}) {
  const todayLocalDate = getTodayLocalDate(plan.timezone, now);
  const status = derivePlanStatus(plan, todayLocalDate);
  const currentDay = computeCurrentPlanDay(plan, todayLocalDate);
  const elapsedProgress =
    plan.durationDays > 0
      ? Math.min(100, Math.round((currentDay / plan.durationDays) * 100))
      : 0;

  return {
    id: plan._id.toString(),
    name: plan.name,
    description: plan.description || '',
    coverMediaId: plan.coverMediaId ? plan.coverMediaId.toString() : null,
    coverMediaContentPath: plan.coverMediaId
      ? `/api/v1/media/${plan.coverMediaId.toString()}/content`
      : null,
    durationDays: plan.durationDays,
    startDate: plan.startDate,
    endDate: plan.endDate,
    timezone: plan.timezone,
    status,
    currentDay,
    elapsedProgress,
    taskCount,
    achievedDays,
    missedDays,
    currentStreak,
    archivedAt: plan.archivedAt,
    createdAt: plan.createdAt,
    updatedAt: plan.updatedAt,
  };
}

export const planService = {
  async createPlan(userId, userTimezone, payload, now = new Date()) {
    const timezone = payload.timezone || userTimezone;
    const todayLocalDate = getTodayLocalDate(timezone, now);
    const maxFutureDate = addDaysToLocalDate(todayLocalDate, 365);

    if (payload.startDate < todayLocalDate) {
      throw new ValidationError('Invalid start date.', [
        { field: 'startDate', message: 'Start date cannot be in the past.' },
      ]);
    }

    if (payload.startDate > maxFutureDate) {
      throw new ValidationError('Invalid start date.', [
        { field: 'startDate', message: 'Start date cannot be more than one year ahead.' },
      ]);
    }

    if (payload.coverMediaId) {
      await mediaService.assertMediaOwnership(payload.coverMediaId, userId);
    }

    const endDate = calculateInclusiveEndDate(payload.startDate, payload.durationDays);

    const plan = await planRepository.create({
      userId,
      name: payload.name.trim(),
      description: payload.description?.trim() || '',
      coverMediaId: payload.coverMediaId || null,
      durationDays: payload.durationDays,
      startDate: payload.startDate,
      endDate,
      timezone,
    });

    return serializePlan(plan, { now });
  },

  async listPlans(userId, { status } = {}, now = new Date()) {
    const plans = await planRepository.findAllByUser(userId);
    const results = [];

    for (const plan of plans) {
      await reconcilePlanAchievements(plan, now);
      const todayLocalDate = getTodayLocalDate(plan.timezone, now);
      const derivedStatus = derivePlanStatus(plan, todayLocalDate);

      if (status && status !== 'ALL') {
        if (derivedStatus !== status) continue;
      } else if (derivedStatus === 'ARCHIVED') {
        continue;
      }

      const [tasks, achievements] = await Promise.all([
        Task.countDocuments({ planId: plan._id, userId, archivedAt: null }),
        taskRepository.findAchievementsForPlan(plan._id, userId),
      ]);
      const stats = computeAchievementStats(achievements);

      results.push(
        serializePlan(plan, {
          taskCount: tasks,
          achievedDays: stats.achievedDays,
          missedDays: stats.missedDays,
          currentStreak: stats.currentStreak,
          now,
        })
      );
    }

    return results;
  },

  async getPlanDetails(userId, planId, now = new Date()) {
    const plan = await planRepository.findByIdAndUser(planId, userId);
    if (!plan) throw new NotFoundError('Plan not found.');

    await reconcilePlanAchievements(plan, now);

    const [activeTasksCount, achievements] = await Promise.all([
      Task.countDocuments({ planId: plan._id, userId, archivedAt: null }),
      taskRepository.findAchievementsForPlan(plan._id, userId),
    ]);
    const stats = computeAchievementStats(achievements);

    return {
      ...serializePlan(plan, {
        taskCount: activeTasksCount,
        achievedDays: stats.achievedDays,
        missedDays: stats.missedDays,
        currentStreak: stats.currentStreak,
        now,
      }),
      achievementSummary: stats,
    };
  },

  async updatePlan(userId, planId, payload, now = new Date()) {
    const plan = await planRepository.findByIdAndUser(planId, userId);
    if (!plan) throw new NotFoundError('Plan not found.');

    const update = {};
    if (payload.name !== undefined) update.name = payload.name.trim();
    if (payload.description !== undefined) update.description = payload.description.trim();
    if (payload.archived !== undefined) {
      update.archivedAt = payload.archived ? now : null;
    }

    const todayLocalDate = getTodayLocalDate(plan.timezone, now);
    const hasStartOrDurationChange =
      payload.startDate !== undefined || payload.durationDays !== undefined;

    if (hasStartOrDurationChange) {
      const nextStartDate = payload.startDate ?? plan.startDate;
      const nextDuration = payload.durationDays ?? plan.durationDays;
      const nextEndDate = calculateInclusiveEndDate(nextStartDate, nextDuration);

      if (payload.startDate !== undefined && payload.startDate !== plan.startDate) {
        if (plan.startDate <= todayLocalDate) {
          throw new ConflictError(
            'Start date cannot be changed once the plan has begun.',
            'HISTORICAL_INTEGRITY_CONFLICT'
          );
        }
        if (nextStartDate < todayLocalDate) {
          throw new ValidationError('Invalid start date.', [
            { field: 'startDate', message: 'Start date cannot be in the past.' },
          ]);
        }
      }

      // Ensure no finalized achievement or daily completion falls outside [nextStartDate, nextEndDate]
      const [outOfRangeAchievements, outOfRangeDaily] = await Promise.all([
        Achievement.countDocuments({
          userId,
          planId: plan._id,
          $or: [
            { localDate: { $lt: nextStartDate } },
            { localDate: { $gt: nextEndDate } },
          ],
        }),
        DailyTask.countDocuments({
          userId,
          planId: plan._id,
          $or: [
            { localDate: { $lt: nextStartDate } },
            { localDate: { $gt: nextEndDate } },
          ],
        }),
      ]);

      if (outOfRangeAchievements > 0 || outOfRangeDaily > 0) {
        throw new ConflictError(
          'Plan dates or duration cannot be shortened past existing historical records.',
          'HISTORICAL_INTEGRITY_CONFLICT'
        );
      }

      if (nextEndDate < todayLocalDate && plan.endDate >= todayLocalDate) {
        throw new ConflictError(
          'End date cannot be moved before today for an active plan.',
          'HISTORICAL_INTEGRITY_CONFLICT'
        );
      }

      update.startDate = nextStartDate;
      update.durationDays = nextDuration;
      update.endDate = nextEndDate;
    }

    let previousMediaId = null;
    if (payload.coverMediaId !== undefined) {
      if (payload.coverMediaId !== null) {
        await mediaService.assertMediaOwnership(payload.coverMediaId, userId);
      }
      if (plan.coverMediaId && plan.coverMediaId.toString() !== payload.coverMediaId) {
        previousMediaId = plan.coverMediaId;
      }
      update.coverMediaId = payload.coverMediaId;
    }

    const updated = await planRepository.updateByIdAndUser(planId, userId, update);

    if (previousMediaId) {
      await mediaService.deleteMediaIfUnreferenced(previousMediaId, userId);
    }

    return this.getPlanDetails(userId, updated._id.toString(), now);
  },

  async archivePlan(userId, planId, now = new Date()) {
    const plan = await planRepository.findByIdAndUser(planId, userId);
    if (!plan) throw new NotFoundError('Plan not found.');

    if (!plan.archivedAt) {
      await planRepository.updateByIdAndUser(planId, userId, { archivedAt: now });
    }
    return { id: plan._id.toString(), archived: true };
  },
};
