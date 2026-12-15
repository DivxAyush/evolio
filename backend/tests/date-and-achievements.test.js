import { describe, it, mock, afterEach } from 'node:test';
import assert from 'node:assert/strict';
import mongoose from 'mongoose';
import {
  calculateInclusiveEndDate,
  computeCurrentPlanDay,
  derivePlanStatus,
  getMonthRange,
  getTodayLocalDate,
} from '../src/utils/date.js';
import {
  computeAchievementStats,
  reconcilePlanAchievements,
} from '../src/services/achievement.service.js';
import { Achievement } from '../src/models/Achievement.js';
import { DailyTask } from '../src/models/DailyTask.js';
import { TaskVersion } from '../src/models/TaskVersion.js';

describe('Date & Plan Calculations', () => {
  it('computes inclusive end dates across month and leap-year boundaries', () => {
    assert.equal(calculateInclusiveEndDate('2026-12-01', 1), '2026-12-01');
    assert.equal(calculateInclusiveEndDate('2026-12-14', 30), '2027-01-12');
    assert.equal(getMonthRange(2024, 2).daysInMonth, 29);
    assert.equal(getMonthRange(2026, 2).daysInMonth, 28);
  });

  it('derives plan status and current day accurately', () => {
    const plan = { startDate: '2026-12-10', endDate: '2026-12-19', durationDays: 10 };
    assert.equal(derivePlanStatus(plan, '2026-12-09'), 'UPCOMING');
    assert.equal(computeCurrentPlanDay(plan, '2026-12-09'), 0);

    assert.equal(derivePlanStatus(plan, '2026-12-14'), 'ACTIVE');
    assert.equal(computeCurrentPlanDay(plan, '2026-12-14'), 5);

    assert.equal(derivePlanStatus(plan, '2026-12-20'), 'COMPLETED');
    assert.equal(computeCurrentPlanDay(plan, '2026-12-20'), 10);
  });

  it('resolves local date respecting plan timezone', () => {
    // 2026-12-14T20:00:00Z is Dec 15 in Asia/Kolkata (+05:30) and Dec 14 in America/New_York (-05:00)
    const utcInstant = new Date('2026-12-14T20:00:00Z');
    assert.equal(getTodayLocalDate('Asia/Kolkata', utcInstant), '2026-12-15');
    assert.equal(getTodayLocalDate('America/New_York', utcInstant), '2026-12-14');
  });
});

describe('Achievement Statistics & Streaks', () => {
  it('computes achieved, missed, successRate, currentStreak and bestStreak without Yellow', () => {
    const stats = computeAchievementStats([
      { localDate: '2026-12-01', status: 'ACHIEVED' },
      { localDate: '2026-12-02', status: 'ACHIEVED' },
      { localDate: '2026-12-03', status: 'MISSED' },
      { localDate: '2026-12-04', status: 'ACHIEVED' },
      { localDate: '2026-12-05', status: 'ACHIEVED' },
      { localDate: '2026-12-06', status: 'ACHIEVED' },
    ]);
    assert.equal(stats.achievedDays, 5);
    assert.equal(stats.missedDays, 1);
    assert.equal(stats.totalEvaluated, 6);
    assert.equal(stats.successRate, 83);
    assert.equal(stats.currentStreak, 3);
    assert.equal(stats.bestStreak, 3);
  });

  it('handles zero evaluated days safely', () => {
    const stats = computeAchievementStats([]);
    assert.equal(stats.achievedDays, 0);
    assert.equal(stats.missedDays, 0);
    assert.equal(stats.successRate, 0);
    assert.equal(stats.currentStreak, 0);
    assert.equal(stats.bestStreak, 0);
  });
});

describe('Next-Day Achievement Reconciliation', () => {
  afterEach(() => {
    mock.restoreAll();
  });

  it('evaluates missed and achieved historical days while keeping zero-task and current days neutral', async () => {
    const userId = new mongoose.Types.ObjectId();
    const planId = new mongoose.Types.ObjectId();
    const task1 = new mongoose.Types.ObjectId();
    const task2 = new mongoose.Types.ObjectId();

    const plan = {
      _id: planId,
      userId,
      startDate: '2026-12-10',
      endDate: '2026-12-20',
      timezone: 'UTC',
    };

    // Today is 2026-12-14 -> eligible closed dates are Dec 10, 11, 12, 13
    const now = new Date('2026-12-14T10:00:00Z');

    // Dec 10: 0 tasks (neutral)
    // Dec 11: task1 only -> task1 completed -> ACHIEVED (1/1)
    // Dec 12: task1 + task2 -> task1 completed, task2 missed -> MISSED (1/2)
    // Dec 13: task1 + task2 -> neither completed -> MISSED (0/2)
    const fakeVersions = [
      { taskId: task1, effectiveFromDate: '2026-12-11', effectiveToDate: null },
      { taskId: task2, effectiveFromDate: '2026-12-12', effectiveToDate: null },
    ];
    const fakeDaily = [
      { taskId: task1, localDate: '2026-12-11', isCompleted: true },
      { taskId: task1, localDate: '2026-12-12', isCompleted: true },
      // Today (Dec 14) completion should NOT trigger Dec 14 evaluation
      { taskId: task1, localDate: '2026-12-14', isCompleted: true },
    ];

    mock.method(Achievement, 'find', () => ({
      select: () => ({ lean: () => ({ exec: async () => [] }) }),
    }));
    mock.method(TaskVersion, 'find', () => ({
      lean: () => ({ exec: async () => fakeVersions }),
    }));
    mock.method(DailyTask, 'find', () => ({
      select: () => ({ lean: () => ({ exec: async () => fakeDaily }) }),
    }));

    const saved = [];
    mock.method(Achievement, 'updateOne', async (_filter, update) => {
      saved.push(update.$setOnInsert);
      return { upsertedCount: 1 };
    });

    const created = await reconcilePlanAchievements(plan, now);

    assert.equal(created.length, 3);
    assert.equal(saved.length, 3);

    // Dec 10 skipped (0 tasks)
    assert.equal(created[0].localDate, '2026-12-11');
    assert.equal(created[0].status, 'ACHIEVED');
    assert.equal(created[0].totalTasks, 1);

    assert.equal(created[1].localDate, '2026-12-12');
    assert.equal(created[1].status, 'MISSED');
    assert.equal(created[1].completedTasks, 1);
    assert.equal(created[1].missedTasks, 1);

    assert.equal(created[2].localDate, '2026-12-13');
    assert.equal(created[2].status, 'MISSED');
    assert.equal(created[2].completedTasks, 0);
    assert.equal(created[2].missedTasks, 2);
  });
});
