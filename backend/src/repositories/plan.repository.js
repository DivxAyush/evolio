import { Plan } from '../models/Plan.js';
import { Task } from '../models/Task.js';
import { TaskVersion } from '../models/TaskVersion.js';
import { DailyTask } from '../models/DailyTask.js';
import { Achievement } from '../models/Achievement.js';
import { getTodayLocalDate } from '../utils/date.js';

export const planRepository = {
  create(data) {
    return Plan.create(data);
  },

  findAllByUser(userId) {
    return Plan.find({ userId }).sort({ createdAt: -1 }).exec();
  },

  findByIdAndUser(planId, userId) {
    return Plan.findOne({ _id: planId, userId }).exec();
  },

  updateByIdAndUser(planId, userId, update) {
    return Plan.findOneAndUpdate(
      { _id: planId, userId },
      { $set: update },
      { new: true, runValidators: true }
    ).exec();
  },

  deleteAllForUser(userId) {
    return Plan.deleteMany({ userId }).exec();
  },

  async ensurePersonalPlan(userId, timezone = 'Asia/Kolkata', now = new Date()) {
    const existing = await Plan.findOne({
      userId,
      archivedAt: null,
    })
      .sort({ isPersonalRoutine: -1, createdAt: -1 })
      .exec();

    if (existing) {
      return existing;
    }

    const todayLocalDate = getTodayLocalDate(timezone, now);
    return Plan.create({
      userId,
      name: 'Daily Routine',
      description: 'Personal daily habits and meals',
      durationDays: 36500,
      isPersonalRoutine: true,
      startDate: todayLocalDate,
      endDate: '2099-12-31',
      timezone: timezone || 'Asia/Kolkata',
    });
  },
};

export const taskRepository = {
  createTask(data) {
    return Task.create(data);
  },

  createVersion(data) {
    return TaskVersion.create(data);
  },

  findTaskByIdAndUser(taskId, userId) {
    return Task.findOne({ _id: taskId, userId }).exec();
  },

  findTasksByPlan(planId, userId) {
    return Task.find({ planId, userId }).sort({ createdAt: 1 }).exec();
  },

  findCurrentVersionsByPlan(planId, userId) {
    return TaskVersion.find({ planId, userId })
      .sort({ taskId: 1, version: -1 })
      .exec();
  },

  findApplicableVersionsForDate(planId, userId, localDate) {
    return TaskVersion.find({
      planId,
      userId,
      effectiveFromDate: { $lte: localDate },
      $or: [
        { effectiveToDate: null },
        { effectiveToDate: { $gte: localDate } },
      ],
    })
      .sort({ createdAt: 1 })
      .exec();
  },

  findLatestVersion(taskId, userId) {
    return TaskVersion.findOne({ taskId, userId }).sort({ version: -1 }).exec();
  },

  findVersionByNumber(taskId, userId, version) {
    return TaskVersion.findOne({ taskId, userId, version }).exec();
  },

  findDailyTasksForDate(planId, userId, localDate) {
    return DailyTask.find({ planId, userId, localDate }).exec();
  },

  findAchievementsForPlan(planId, userId) {
    return Achievement.find({ planId, userId }).sort({ localDate: 1 }).exec();
  },

  findAchievementsInRange(planId, userId, startDate, endDate) {
    return Achievement.find({
      planId,
      userId,
      localDate: { $gte: startDate, $lte: endDate },
    })
      .sort({ localDate: 1 })
      .exec();
  },

  findAchievementForDay(planId, userId, localDate) {
    return Achievement.findOne({ planId, userId, localDate }).exec();
  },
};
