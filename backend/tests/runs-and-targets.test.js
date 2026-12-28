import { describe, it, mock, afterEach } from 'node:test';
import assert from 'node:assert/strict';
import request from 'supertest';
import jwt from 'jsonwebtoken';
import mongoose from 'mongoose';
import { createApp } from '../src/app.js';
import { env } from '../src/config/env.js';
import { User } from '../src/models/User.js';
import { Run } from '../src/models/Run.js';
import { userRepository } from '../src/repositories/user.repository.js';
import { calculateDailyNutritionTargets } from '../src/services/nutrition.service.js';
import { downsampleRoutePoints, runService } from '../src/services/run.service.js';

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

describe('Custom nutrition targets & Stridio running endpoints', () => {
  const app = createApp();

  afterEach(() => {
    mock.restoreAll();
  });

  it('respects customCalorieTarget and customProteinTarget overrides while keeping auto values', () => {
    const autoOnly = calculateDailyNutritionTargets({
      heightCm: 175,
      weightKg: 70,
      age: 25,
      gender: 'MALE',
      fitnessGoal: 'GAIN',
    });
    const customized = calculateDailyNutritionTargets({
      heightCm: 175,
      weightKg: 70,
      age: 25,
      gender: 'MALE',
      fitnessGoal: 'GAIN',
      customCalorieTarget: 3100,
      customProteinTarget: 175,
    });

    assert.equal(autoOnly.isCustomTargets, false);
    assert.equal(autoOnly.targetCalories, autoOnly.autoCalories);
    assert.equal(customized.isCustomTargets, true);
    assert.equal(customized.targetCalories, 3100);
    assert.equal(customized.targetProteinGrams, 175);
    assert.equal(customized.autoCalories, autoOnly.autoCalories);
    assert.equal(customized.autoProteinGrams, autoOnly.autoProteinGrams);
  });

  it('supports PATCH /api/v1/users/me with custom calorie & protein targets', async () => {
    const userId = new mongoose.Types.ObjectId().toString();
    mock.method(User, 'findById', () => ({
      select: async () => ({
        _id: userId,
        email: 'ayush@example.com',
        fullName: 'Ayush',
        timezone: 'Asia/Kolkata',
      }),
    }));
    mock.method(userRepository, 'findById', async () => ({
      _id: userId,
      fullName: 'Ayush',
      email: 'ayush@example.com',
      timezone: 'Asia/Kolkata',
      themePreference: 'DARK',
      heightCm: 175,
      weightKg: 70,
      fitnessGoal: 'GAIN',
    }));
    mock.method(userRepository, 'updateById', async () => ({
      _id: userId,
      fullName: 'Ayush',
      email: 'ayush@example.com',
      timezone: 'Asia/Kolkata',
      themePreference: 'DARK',
      heightCm: 175,
      weightKg: 70,
      fitnessGoal: 'GAIN',
      customCalorieTarget: 2950,
      customProteinTarget: 165,
      createdAt: new Date(),
      updatedAt: new Date(),
    }));

    const res = await request(app)
      .patch('/api/v1/users/me')
      .set('Authorization', makeAuthHeader(userId))
      .send({
        customCalorieTarget: 2950,
        customProteinTarget: 165,
      });

    assert.equal(res.status, 200);
    assert.equal(res.body.data.user.nutritionTargets.isCustomTargets, true);
    assert.equal(res.body.data.user.nutritionTargets.targetCalories, 2950);
    assert.equal(res.body.data.user.nutritionTargets.targetProteinGrams, 165);
  });

  it('validates and dispatches POST /api/v1/runs, GET /summary, GET /calendar, DELETE /:runId', async () => {
    const userId = new mongoose.Types.ObjectId().toString();
    const runId = new mongoose.Types.ObjectId().toString();
    mock.method(User, 'findById', () => ({
      select: async () => ({
        _id: userId,
        email: 'runner@example.com',
        fullName: 'Runner',
        timezone: 'Asia/Kolkata',
      }),
    }));

    mock.method(runService, 'createRun', async (_uid, _tz, payload) => ({
      id: runId,
      clientRunId: payload.clientRunId,
      title: payload.title || 'Morning Run',
      localDate: '2026-12-16',
      distanceMeters: payload.distanceMeters,
      movingSeconds: payload.movingSeconds,
      routePoints: payload.routePoints,
    }));

    mock.method(runService, 'getDashboardRunSummary', async () => ({
      hasData: true,
      todayDistanceMeters: 5000,
      todayMovingSeconds: 1720,
      todayRunsCount: 1,
      monthDistanceMeters: 15000,
      monthMovingSeconds: 5100,
      monthRunsCount: 3,
      latestRun: { id: runId, distanceMeters: 5000 },
    }));

    mock.method(runService, 'getRunCalendar', async () => ({
      year: 2026,
      month: 12,
      todayLocalDate: '2026-12-16',
      monthTotals: {
        runsCount: 3,
        distanceMeters: 15000,
        movingSeconds: 5100,
        caloriesBurned: 1080,
        avgPaceSecondsPerKm: 340,
      },
      days: [],
    }));

    mock.method(runService, 'deleteRun', async () => ({ deletedId: runId }));

    const createRes = await request(app)
      .post('/api/v1/runs')
      .set('Authorization', makeAuthHeader(userId))
      .send({
        clientRunId: 'run-client-001',
        title: 'Evening Stride',
        startedAt: '2026-12-16T01:00:00.000Z',
        endedAt: '2026-12-16T01:30:00.000Z',
        durationSeconds: 1800,
        movingSeconds: 1720,
        distanceMeters: 5000,
        avgPaceSecondsPerKm: 344,
        bestPaceSecondsPerKm: 310,
        caloriesBurned: 360,
        splits: [{ km: 1, durationSeconds: 340, paceSecondsPerKm: 340 }],
        routePoints: [
          { lat: 28.6139, lng: 77.209, ts: 1700000000000, speed: 3.1 },
        ],
      });

    assert.equal(createRes.status, 201);
    assert.equal(createRes.body.data.run.distanceMeters, 5000);

    const summaryRes = await request(app)
      .get('/api/v1/runs/summary')
      .set('Authorization', makeAuthHeader(userId));
    assert.equal(summaryRes.status, 200);
    assert.equal(summaryRes.body.data.summary.hasData, true);
    assert.equal(summaryRes.body.data.summary.monthRunsCount, 3);

    const calRes = await request(app)
      .get('/api/v1/runs/calendar?year=2026&month=12')
      .set('Authorization', makeAuthHeader(userId));
    assert.equal(calRes.status, 200);
    assert.equal(calRes.body.data.monthTotals.distanceMeters, 15000);

    const delRes = await request(app)
      .delete(`/api/v1/runs/${runId}`)
      .set('Authorization', makeAuthHeader(userId));
    assert.equal(delRes.status, 200);
    assert.equal(delRes.body.data.deletedId, runId);
  });

  it('downsamples dense GPS routePoints safely while keeping start & end coordinates', () => {
    const dense = Array.from({ length: 1200 }, (_, i) => ({
      lat: 28.6 + i * 0.0001,
      lng: 77.2 + i * 0.0001,
      ts: 1700000000000 + i * 1000,
      speed: 3.0,
    }));
    const compact = downsampleRoutePoints(dense, 280);
    assert.equal(compact.length, 280);
    assert.deepEqual(compact[0], dense[0]);
    assert.deepEqual(compact[compact.length - 1], dense[dense.length - 1]);
  });

  it('accepts >100KB 2-hour dense route payloads and handles concurrent duplicate clientRunId cleanly', async () => {
    const userId = new mongoose.Types.ObjectId().toString();
    const runId = new mongoose.Types.ObjectId();

    mock.method(User, 'findById', () => ({
      select: async () => ({
        _id: userId,
        email: 'marathoner@example.com',
        fullName: 'Marathoner',
        timezone: 'Asia/Kolkata',
      }),
    }));

    let receivedPointCount = 0;
    mock.method(runService, 'createRun', async (_uid, _tz, payload) => {
      receivedPointCount = payload.routePoints.length;
      return {
        id: runId.toString(),
        clientRunId: payload.clientRunId,
        title: 'Morning Run',
        localDate: '2026-12-27',
        distanceMeters: payload.distanceMeters,
        movingSeconds: payload.movingSeconds,
        routePoints: payload.routePoints.slice(0, 2),
      };
    });

    const twoHourPoints = Array.from({ length: 2400 }, (_, i) => ({
      lat: 28.6139 + i * 0.00005,
      lng: 77.209 + i * 0.00005,
      ts: 1700000000000 + i * 3000,
      speed: 3.2,
    }));
    const body = {
      clientRunId: 'run-2hr-dense-001',
      startedAt: '2026-12-27T01:00:00.000Z',
      endedAt: '2026-12-27T03:00:00.000Z',
      durationSeconds: 7200,
      movingSeconds: 7050,
      distanceMeters: 21100,
      avgPaceSecondsPerKm: 334,
      bestPaceSecondsPerKm: 295,
      caloriesBurned: 1480,
      splits: Array.from({ length: 21 }, (_, idx) => ({
        km: idx + 1,
        durationSeconds: 334,
        paceSecondsPerKm: 334,
      })),
      routePoints: twoHourPoints,
    };

    assert.ok(Buffer.byteLength(JSON.stringify(body), 'utf8') > 100 * 1024);

    const res = await request(app)
      .post('/api/v1/runs')
      .set('Authorization', makeAuthHeader(userId))
      .send(body);
    assert.equal(res.status, 201);
    assert.equal(receivedPointCount, 2400);
    mock.restoreAll();

    // Also verify runService.createRun handles E11000 concurrent duplicate idempotently
    mock.method(userRepository, 'findById', async () => ({
      _id: userId,
      timezone: 'Asia/Kolkata',
      weightKg: 68,
    }));
    let findCalls = 0;
    const existingDoc = {
      _id: runId,
      clientRunId: 'run-dup-001',
      title: 'Morning Run',
      localDate: '2026-12-27',
      startedAt: new Date('2026-12-27T01:00:00.000Z'),
      endedAt: new Date('2026-12-27T03:00:00.000Z'),
      durationSeconds: 7200,
      movingSeconds: 7050,
      distanceMeters: 21100,
      avgPaceSecondsPerKm: 334,
      bestPaceSecondsPerKm: 295,
      caloriesBurned: 1480,
      splits: [],
      routePoints: [],
      createdAt: new Date(),
    };
    mock.method(Run, 'findOne', () => ({
      lean: () => ({
        exec: async () => {
          findCalls += 1;
          return findCalls === 1 ? null : existingDoc;
        },
      }),
    }));
    mock.method(Run, 'create', async () => {
      const err = new Error('Duplicate key');
      err.code = 11000;
      throw err;
    });

    const deduped = await runService.createRun(userId, 'Asia/Kolkata', {
      clientRunId: 'run-dup-001',
      startedAt: '2026-12-27T01:00:00.000Z',
      endedAt: '2026-12-27T03:00:00.000Z',
      durationSeconds: 7200,
      movingSeconds: 7050,
      distanceMeters: 21100,
    });
    assert.equal(deduped.id, runId.toString());
    assert.equal(deduped.distanceMeters, 21100);
  });
});
