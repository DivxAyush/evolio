import { describe, it, mock, afterEach } from 'node:test';
import assert from 'node:assert/strict';
import request from 'supertest';
import jwt from 'jsonwebtoken';
import mongoose from 'mongoose';
import { createApp } from '../src/app.js';
import { env } from '../src/config/env.js';
import { User } from '../src/models/User.js';
import { calculateDailyNutritionTargets } from '../src/services/nutrition.service.js';
import { dailyService } from '../src/services/daily.service.js';
import { taskService } from '../src/services/task.service.js';
import { nutritionService } from '../src/services/nutrition.service.js';
import { userRepository } from '../src/repositories/user.repository.js';

env.JWT_ACCESS_SECRET = 'test_access_secret_at_least_32_characters_long';
env.JWT_REFRESH_SECRET = 'test_refresh_secret_at_least_32_characters_long';

function makeAuthHeader(userId) {
  const token = jwt.sign(
    { sub: userId, type: 'access', jti: 'test-jti' },
    env.JWT_ACCESS_SECRET,
    { expiresIn: '15m' }
  );
  return `Bearer ${token}`;
}

describe('Nutrition Targets, Direct Tasks & Missed Alerts', () => {
  const app = createApp();

  afterEach(() => {
    mock.restoreAll();
  });

  it('computes higher calories for GAIN and higher protein/lower calories for LOSS', () => {
    const gainTargets = calculateDailyNutritionTargets({
      heightCm: 175,
      weightKg: 70,
      age: 25,
      gender: 'MALE',
      fitnessGoal: 'GAIN',
    });
    const lossTargets = calculateDailyNutritionTargets({
      heightCm: 175,
      weightKg: 70,
      age: 25,
      gender: 'MALE',
      fitnessGoal: 'LOSS',
    });

    assert.equal(gainTargets.configured, true);
    assert.equal(lossTargets.configured, true);
    assert.ok(gainTargets.targetCalories > gainTargets.maintenanceCalories);
    assert.ok(lossTargets.targetCalories < lossTargets.maintenanceCalories);
    assert.ok(lossTargets.targetProteinGrams >= gainTargets.targetProteinGrams);
  });

  it('supports POST /api/v1/tasks without planId', async () => {
    const userId = new mongoose.Types.ObjectId().toString();
    mock.method(User, 'findById', () => ({
      select: async () => ({
        _id: userId,
        email: 'ayush@example.com',
        fullName: 'Ayush',
        timezone: 'Asia/Kolkata',
        role: 'USER',
        proExpiresAt: new Date(Date.now() + 86400000),
      }),
    }));

    mock.method(taskService, 'createDirectTask', async (_uid, _tz, payload) => ({
      id: new mongoose.Types.ObjectId().toString(),
      planId: new mongoose.Types.ObjectId().toString(),
      name: payload.name,
      category: payload.category,
      reminderEnabled: payload.reminderEnabled,
      reminderTime: payload.reminderTime,
    }));

    const res = await request(app)
      .post('/api/v1/tasks')
      .set('Authorization', makeAuthHeader(userId))
      .send({
        name: 'Morning Hydration',
        category: 'DAILY_HABIT',
        reminderEnabled: true,
        reminderTime: '08:00',
      });

    assert.equal(res.status, 201);
    assert.equal(res.body.data.task.name, 'Morning Hydration');
  });

  it('supports POST /api/v1/nutrition/logs and GET /api/v1/nutrition/today', async () => {
    const userId = new mongoose.Types.ObjectId().toString();
    mock.method(User, 'findById', () => ({
      select: async () => ({
        _id: userId,
        email: 'ayush@example.com',
        fullName: 'Ayush',
        timezone: 'Asia/Kolkata',
        role: 'USER',
        proExpiresAt: new Date(Date.now() + 86400000),
      }),
    }));

    mock.method(nutritionService, 'createFoodLog', async (_uid, _tz, payload) => ({
      id: new mongoose.Types.ObjectId().toString(),
      localDate: '2026-12-15',
      name: payload.name,
      calories: payload.calories,
      proteinGrams: payload.proteinGrams,
      source: payload.source,
    }));

    const res = await request(app)
      .post('/api/v1/nutrition/logs')
      .set('Authorization', makeAuthHeader(userId))
      .send({
        name: 'Paneer Tikka',
        calories: 420,
        proteinGrams: 28,
        source: 'MANUAL',
      });

    assert.equal(res.status, 201);
    assert.equal(res.body.data.log.calories, 420);
    assert.equal(res.body.data.log.proteinGrams, 28);
  });

  it('marks missed alerts as read without advancing past today', async () => {
    const userId = new mongoose.Types.ObjectId().toString();
    let updatedPayload = null;
    mock.method(userRepository, 'findById', async () => ({
      _id: userId,
      timezone: 'UTC',
      lastMissedAlertReadDate: null,
    }));
    mock.method(userRepository, 'updateById', async (_uid, update) => {
      updatedPayload = update;
      return {};
    });

    const result = await dailyService.markMissedAlertsRead(
      userId,
      'UTC',
      { upToDate: '2026-12-14' },
      new Date('2026-12-15T10:00:00Z')
    );

    assert.equal(result.lastMissedAlertReadDate, '2026-12-14');
    assert.equal(updatedPayload.$set.lastMissedAlertReadDate, '2026-12-14');
  });

  it('calculateDailyNutritionTargets matches MAINTAIN, custom overrides, and short/light 40kg 120cm floor', () => {
    const lightShortLoss = calculateDailyNutritionTargets({
      heightCm: 120,
      weightKg: 40,
      age: 25,
      gender: 'MALE',
      fitnessGoal: 'LOSS',
    });
    assert.equal(lightShortLoss.targetCalories, 1200);
    assert.equal(lightShortLoss.targetProteinGrams, 68);

    const maintainTargets = calculateDailyNutritionTargets({
      heightCm: 175,
      weightKg: 70,
      age: 25,
      gender: 'MALE',
      fitnessGoal: 'MAINTAIN',
    });
    assert.equal(maintainTargets.targetCalories, maintainTargets.maintenanceCalories);
    assert.equal(maintainTargets.targetProteinGrams, 98);

    const customTargets = calculateDailyNutritionTargets({
      heightCm: 175,
      weightKg: 70,
      age: 25,
      gender: 'MALE',
      fitnessGoal: 'GAIN',
      customCalorieTarget: 2800,
      customProteinTarget: 150,
    });
    assert.equal(customTargets.isCustomTargets, true);
    assert.equal(customTargets.targetCalories, 2800);
    assert.equal(customTargets.targetProteinGrams, 150);
  });
});
