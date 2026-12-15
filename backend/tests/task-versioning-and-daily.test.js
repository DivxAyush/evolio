import { describe, it, mock, afterEach } from 'node:test';
import assert from 'node:assert/strict';
import mongoose from 'mongoose';
import { taskService } from '../src/services/task.service.js';
import { dailyService } from '../src/services/daily.service.js';
import { planRepository, taskRepository } from '../src/repositories/plan.repository.js';
import { TaskVersion } from '../src/models/TaskVersion.js';
import { DailyTask } from '../src/models/DailyTask.js';
import { ForbiddenError } from '../src/utils/errors.js';

describe('Task Versioning & Historical Integrity', () => {
  afterEach(() => {
    mock.restoreAll();
  });

  it('creates next-day TaskVersion on content edit while keeping reminder-only edit immediate', async () => {
    const userId = new mongoose.Types.ObjectId().toString();
    const planId = new mongoose.Types.ObjectId();
    const taskId = new mongoose.Types.ObjectId();
    const now = new Date('2026-12-14T10:00:00Z');

    const fakePlan = {
      _id: planId,
      userId,
      startDate: '2026-12-10',
      endDate: '2026-12-20',
      timezone: 'UTC',
      archivedAt: null,
    };

    const fakeTask = {
      _id: taskId,
      userId,
      planId,
      currentVersion: 1,
      reminderEnabled: false,
      reminderTime: null,
      archivedAt: null,
      save: mock.fn(async () => {}),
    };

    const fakeVersion1 = {
      _id: new mongoose.Types.ObjectId(),
      taskId,
      userId,
      planId,
      version: 1,
      name: 'Boiled Eggs',
      tag: 'High Protein',
      description: '5 eggs daily',
      category: 'FOOD',
      mediaId: null,
      nutrition: { calories: 390, proteinGrams: 32, carbsGrams: 3, fatGrams: 26, isEstimated: false, source: 'MANUAL' },
      effectiveFromDate: '2026-12-10',
      effectiveToDate: null,
      save: mock.fn(async () => {}),
    };

    mock.method(taskRepository, 'findTaskByIdAndUser', async () => fakeTask);
    mock.method(planRepository, 'findByIdAndUser', async () => fakePlan);
    mock.method(taskRepository, 'findLatestVersion', async () => fakeVersion1);

    // 1. Reminder-only update
    const reminderRes = await taskService.updateTask(
      userId,
      taskId.toString(),
      { reminderEnabled: true, reminderTime: '17:00' },
      now
    );
    assert.equal(reminderRes.takesEffectTomorrow, false);
    assert.equal(fakeTask.reminderEnabled, true);
    assert.equal(fakeTask.reminderTime, '17:00');
    assert.equal(fakeTask.currentVersion, 1);

    // 2. Content edit creates version 2 effective tomorrow (2026-12-15)
    let createdVersionData = null;
    mock.method(taskRepository, 'createVersion', async (data) => {
      createdVersionData = data;
      return { ...data, _id: new mongoose.Types.ObjectId() };
    });

    const editRes = await taskService.updateTask(
      userId,
      taskId.toString(),
      { name: '6 Boiled Eggs' },
      now
    );
    assert.equal(editRes.takesEffectTomorrow, true);
    assert.equal(editRes.effectiveFromDate, '2026-12-15');
    assert.equal(fakeVersion1.effectiveToDate, '2026-12-14');
    assert.equal(fakeTask.currentVersion, 2);
    assert.equal(createdVersionData.effectiveFromDate, '2026-12-15');
    assert.equal(createdVersionData.name, '6 Boiled Eggs');
  });

  it('keeps today in denominator when archiving an active task', async () => {
    const userId = new mongoose.Types.ObjectId().toString();
    const planId = new mongoose.Types.ObjectId();
    const taskId = new mongoose.Types.ObjectId();
    const now = new Date('2026-12-14T10:00:00Z');

    const fakeTask = {
      _id: taskId,
      userId,
      planId,
      archivedAt: null,
      archivedEffectiveDate: null,
      reminderEnabled: true,
      save: mock.fn(async () => {}),
    };
    const fakePlan = {
      _id: planId,
      userId,
      startDate: '2026-12-10',
      endDate: '2026-12-20',
      timezone: 'UTC',
    };

    mock.method(taskRepository, 'findTaskByIdAndUser', async () => fakeTask);
    mock.method(planRepository, 'findByIdAndUser', async () => fakePlan);
    mock.method(TaskVersion, 'deleteMany', async () => ({ deletedCount: 0 }));
    let closedUpdate = null;
    mock.method(TaskVersion, 'updateMany', async (_filter, update) => {
      closedUpdate = update;
      return { modifiedCount: 1 };
    });

    const res = await taskService.archiveTask(userId, taskId.toString(), now);
    assert.equal(res.archived, true);
    assert.equal(res.archivedEffectiveDate, '2026-12-15');
    assert.equal(closedUpdate.$set.effectiveToDate, '2026-12-14');
    assert.equal(fakeTask.reminderEnabled, false);
  });

  it('rejects historical completion modifications on past or future dates', async () => {
    const userId = new mongoose.Types.ObjectId().toString();
    const planId = new mongoose.Types.ObjectId();
    const taskId = new mongoose.Types.ObjectId();
    const now = new Date('2026-12-14T10:00:00Z');

    mock.method(taskRepository, 'findTaskByIdAndUser', async () => ({
      _id: taskId,
      userId,
      planId,
    }));
    mock.method(planRepository, 'findByIdAndUser', async () => ({
      _id: planId,
      userId,
      startDate: '2026-12-10',
      endDate: '2026-12-20',
      timezone: 'UTC',
      archivedAt: null,
    }));

    await assert.rejects(
      () =>
        dailyService.setTaskCompletion(
          userId,
          '2026-12-13',
          taskId.toString(),
          { isCompleted: true },
          now
        ),
      ForbiddenError
    );

    await assert.rejects(
      () =>
        dailyService.setTaskCompletion(
          userId,
          '2026-12-15',
          taskId.toString(),
          { isCompleted: true },
          now
        ),
      ForbiddenError
    );
  });

  it('performs idempotent atomic completion upsert for today', async () => {
    const userId = new mongoose.Types.ObjectId().toString();
    const planId = new mongoose.Types.ObjectId();
    const taskId = new mongoose.Types.ObjectId();
    const now = new Date('2026-12-14T10:00:00Z');

    const fakeTask = {
      _id: taskId,
      userId,
      planId,
      reminderEnabled: false,
      reminderTime: null,
    };
    const fakeVersion = {
      taskId,
      version: 1,
      name: 'Read a book',
      tag: 'Growth',
      description: '10 pages daily',
      category: 'DAILY_HABIT',
      mediaId: null,
      nutrition: null,
    };

    mock.method(taskRepository, 'findTaskByIdAndUser', async () => fakeTask);
    mock.method(planRepository, 'findByIdAndUser', async () => ({
      _id: planId,
      userId,
      startDate: '2026-12-10',
      endDate: '2026-12-20',
      timezone: 'UTC',
      archivedAt: null,
    }));
    mock.method(taskRepository, 'findApplicableVersionsForDate', async () => [fakeVersion]);
    mock.method(DailyTask, 'findOneAndUpdate', () => ({
      exec: async () => ({
        taskId,
        taskVersion: 1,
        isCompleted: true,
        completedAt: now,
        taskSnapshot: {
          name: 'Read a book',
          tag: 'Growth',
          description: '10 pages daily',
          category: 'DAILY_HABIT',
          mediaId: null,
          nutrition: null,
        },
      }),
    }));
    mock.method(taskRepository, 'findDailyTasksForDate', async () => [
      { taskId, isCompleted: true },
    ]);

    const res = await dailyService.setTaskCompletion(
      userId,
      '2026-12-14',
      taskId.toString(),
      { isCompleted: true },
      now
    );

    assert.equal(res.task.isCompleted, true);
    assert.equal(res.progress.totalTasks, 1);
    assert.equal(res.progress.completedTasks, 1);
    assert.equal(res.progress.completionPercentage, 100);
  });
});
