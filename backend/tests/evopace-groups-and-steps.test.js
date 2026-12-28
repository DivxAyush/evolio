import { describe, it, mock, afterEach } from 'node:test';
import assert from 'node:assert/strict';
import { DateTime } from 'luxon';
import request from 'supertest';
import jwt from 'jsonwebtoken';
import mongoose from 'mongoose';
import { createApp } from '../src/app.js';
import { env } from '../src/config/env.js';
import { DailyStepLog } from '../src/models/DailyStepLog.js';
import { EvoGroup } from '../src/models/EvoGroup.js';
import { EvoGroupInvite } from '../src/models/EvoGroupInvite.js';
import { Run } from '../src/models/Run.js';
import { User } from '../src/models/User.js';
import { userRepository } from '../src/repositories/user.repository.js';
import { generateUserCode, serializeUser } from '../src/services/auth.service.js';
import { groupService } from '../src/services/group.service.js';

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

describe('EvoPace steps, dashboard, userCode & Evo Pass Groups', () => {
  const app = createApp();

  afterEach(() => {
    mock.restoreAll();
  });

  it('generates alphanumeric userCode and includes it in serializeUser', () => {
    for (let i = 0; i < 15; i += 1) {
      const code = generateUserCode();
      assert.match(code, /^EV[A-Z0-9]{6}$/);
      assert.match(code, /[A-Z]/);
      assert.match(code, /[0-9]/);
    }

    const dto = serializeUser({
      _id: new mongoose.Types.ObjectId(),
      fullName: 'Ayush',
      email: 'ayush@example.com',
      userCode: 'EV7K9M2X',
      timezone: 'Asia/Kolkata',
      themePreference: 'DARK',
      role: 'USER',
    });
    assert.equal(dto.userCode, 'EV7K9M2X');
  });

  it('blocks free users with 403 PRO_REQUIRED on group creation and invite accept', async () => {
    const freeUserId = new mongoose.Types.ObjectId().toString();
    mock.method(User, 'findById', () => ({
      select: async () => ({
        _id: freeUserId,
        email: 'free@example.com',
        fullName: 'Free Runner',
        timezone: 'Asia/Kolkata',
        role: 'USER',
        proExpiresAt: null,
      }),
    }));

    const createRes = await request(app)
      .post('/api/v1/groups')
      .set('Authorization', makeAuthHeader(freeUserId))
      .send({ name: 'Morning Crew' });

    assert.equal(createRes.status, 403);
    assert.equal(createRes.body.code, 'PRO_REQUIRED');

    const inviteId = new mongoose.Types.ObjectId().toString();
    mock.method(EvoGroupInvite, 'findOne', () => ({
      exec: async () => ({
        _id: inviteId,
        groupId: new mongoose.Types.ObjectId(),
        inviteeId: freeUserId,
        status: 'PENDING',
        async save() {},
      }),
    }));

    const acceptRes = await request(app)
      .post(`/api/v1/groups/invites/${inviteId}/respond`)
      .set('Authorization', makeAuthHeader(freeUserId))
      .send({ action: 'ACCEPT' });

    assert.equal(acceptRes.status, 403);
    assert.equal(acceptRes.body.code, 'PRO_REQUIRED');
  });

  it('accepts WALK sessions with steps and serves EvoPace dashboard + PUT /runs/steps', async () => {
    const userId = new mongoose.Types.ObjectId();
    const uidStr = userId.toString();

    mock.method(User, 'findById', () => ({
      select: async () => ({
        _id: uidStr,
        email: 'walker@example.com',
        fullName: 'Walker',
        timezone: 'Asia/Kolkata',
        role: 'USER',
      }),
    }));
    mock.method(userRepository, 'findById', async () => ({
      _id: userId,
      fullName: 'Walker',
      email: 'walker@example.com',
      timezone: 'Asia/Kolkata',
      weightKg: 70,
    }));

    mock.method(Run, 'findOne', () => ({
      lean: () => ({ exec: async () => null }),
      sort: () => ({
        select: () => ({
          lean: () => ({
            exec: async () => ({
              title: 'Longest Run',
              localDate: '2026-12-12',
              distanceMeters: 10250,
              bestPaceSecondsPerKm: 280,
            }),
          }),
        }),
      }),
    }));

    mock.method(Run, 'create', async (doc) => ({
      toObject: () => ({
        _id: new mongoose.Types.ObjectId(),
        ...doc,
        createdAt: new Date(),
      }),
    }));
    mock.method(Run, 'find', () => {
      const chain = {
        select: () => chain,
        sort: () => chain,
        lean: () => ({
          exec: async () => [
            {
              _id: new mongoose.Types.ObjectId(),
              clientRunId: 'walk-1',
              title: 'Morning Walk',
              activityType: 'WALK',
              steps: 4200,
              localDate: '2026-12-27',
              startedAt: new Date('2026-12-27T07:00:00Z'),
              endedAt: new Date('2026-12-27T07:45:00Z'),
              durationSeconds: 2700,
              movingSeconds: 2600,
              distanceMeters: 3200,
              avgPaceSecondsPerKm: 812,
              bestPaceSecondsPerKm: 750,
              caloriesBurned: 161,
              splits: [],
              routePoints: [],
            },
          ],
        }),
      };
      return chain;
    });
    mock.method(Run, 'aggregate', async () => [
      { _id: '2026-12-20', totalSteps: 11400 },
    ]);

    mock.method(DailyStepLog, 'findOneAndUpdate', () => ({
      lean: () => ({
        exec: async () => ({ localDate: '2026-12-27', steps: 5300 }),
      }),
    }));
    mock.method(DailyStepLog, 'findOne', () => ({
      sort: () => ({
        select: () => ({
          lean: () => ({
            exec: async () => ({ localDate: '2026-12-20', steps: 11400 }),
          }),
        }),
      }),
      select: () => ({
        lean: () => ({
          exec: async () => ({ localDate: '2026-12-27', steps: 5300 }),
        }),
      }),
    }));
    mock.method(DailyStepLog, 'find', () => ({
      select: () => ({
        lean: () => ({
          exec: async () => [{ localDate: '2026-12-27', steps: 5300 }],
        }),
      }),
    }));

    const walkRes = await request(app)
      .post('/api/v1/runs')
      .set('Authorization', makeAuthHeader(uidStr))
      .send({
        clientRunId: 'walk-1',
        activityType: 'WALK',
        steps: 4200,
        localDate: '2026-12-27',
        startedAt: '2026-12-27T07:00:00.000Z',
        endedAt: '2026-12-27T07:45:00.000Z',
        durationSeconds: 2700,
        movingSeconds: 2600,
        distanceMeters: 3200,
      });

    assert.equal(walkRes.status, 201);
    assert.equal(walkRes.body.data.run.activityType, 'WALK');
    assert.equal(walkRes.body.data.run.steps, 4200);

    const stepRes = await request(app)
      .put('/api/v1/runs/steps')
      .set('Authorization', makeAuthHeader(uidStr))
      .send({ localDate: '2026-12-27', steps: 5300 });
    assert.equal(stepRes.status, 200);
    assert.equal(stepRes.body.data.steps, 5300);

    const dashRes = await request(app)
      .get('/api/v1/runs/dashboard?date=2026-12-27&year=2026&month=12')
      .set('Authorization', makeAuthHeader(uidStr));

    assert.equal(dashRes.status, 200);
    const dash = dashRes.body.data.dashboard;
    assert.equal(dash.dayStats.steps, 5300);
    assert.equal(dash.dayStats.walksCount, 1);
    assert.equal(dash.personalRecords.bestRunDistanceMeters, 10250);
    assert.equal(dash.personalRecords.bestDaySteps, 11400);
    assert.equal(dash.monthStats.dailySeries.length, 31);
  });

  it('assigns ranks 1, 2, 3 only to top 3 and null to 4th+ in group leaderboard', async () => {
    const u1 = new mongoose.Types.ObjectId();
    const u2 = new mongoose.Types.ObjectId();
    const u3 = new mongoose.Types.ObjectId();
    const u4 = new mongoose.Types.ObjectId();

    mock.method(EvoGroup, 'findById', () => ({
      lean: () => ({
        exec: async () => ({
          _id: new mongoose.Types.ObjectId(),
          name: 'Stride Club',
          ownerId: u1,
          memberIds: [u1, u2, u3, u4],
        }),
      }),
    }));

    mock.method(User, 'find', () => ({
      select: () => ({
        lean: () => ({
          exec: async () => [
            { _id: u1, fullName: 'Ayush', userCode: 'EV111111', timezone: 'Asia/Kolkata' },
            { _id: u2, fullName: 'Rohan', userCode: 'EV222222', timezone: 'Asia/Kolkata' },
            { _id: u3, fullName: 'Kabir', userCode: 'EV333333', timezone: 'Asia/Kolkata' },
            { _id: u4, fullName: 'Vikas', userCode: 'EV444444', timezone: 'Asia/Kolkata' },
          ],
        }),
      }),
    }));

    const now = new Date('2026-12-27T10:00:00.000Z');
    mock.method(DailyStepLog, 'find', () => ({
      select: () => ({
        lean: () => ({
          exec: async () => [
            { userId: u1, localDate: '2026-12-27', steps: 8200, distanceMeters: 6100 },
            { userId: u2, localDate: '2026-12-27', steps: 10500, distanceMeters: 7800 },
            { userId: u3, localDate: '2026-12-27', steps: 5400, distanceMeters: 4000 },
            { userId: u4, localDate: '2026-12-27', steps: 2100, distanceMeters: 1500 },
          ],
        }),
      }),
    }));
    mock.method(Run, 'find', () => ({
      select: () => ({
        lean: () => ({ exec: async () => [] }),
      }),
    }));
    mock.method(EvoGroupInvite, 'find', () => {
      const chain = {
        populate: () => chain,
        sort: () => chain,
        lean: () => ({ exec: async () => [] }),
      };
      return chain;
    });

    const { group } = await groupService.getGroupDetails(
      u1.toString(),
      new mongoose.Types.ObjectId().toString(),
      'Asia/Kolkata',
      now
    );

    assert.equal(group.leaderboard.length, 4);
    assert.equal(group.leaderboard[0].fullName, 'Rohan');
    assert.equal(group.leaderboard[0].rank, 1);
    assert.equal(group.leaderboard[1].fullName, 'Ayush');
    assert.equal(group.leaderboard[1].rank, 2);
    assert.equal(group.leaderboard[2].fullName, 'Kabir');
    assert.equal(group.leaderboard[2].rank, 3);
    assert.equal(group.leaderboard[3].fullName, 'Vikas');
    assert.equal(group.leaderboard[3].rank, null);
  });

  it('maintains webPortalAccess flag for Evo Pass users on GET /api/v1/auth/portal-access', async () => {
    const freeId = new mongoose.Types.ObjectId().toString();
    mock.method(User, 'findById', (id) => ({
      select: async () => ({
        _id: id,
        email: 'user@example.com',
        fullName: 'User',
        timezone: 'Asia/Kolkata',
        role: 'USER',
        proExpiresAt: id === freeId ? null : new Date(Date.now() + 86400000),
        webPortalAccess: id !== freeId,
      }),
    }));

    const freeRes = await request(app)
      .get('/api/v1/auth/portal-access')
      .set('Authorization', makeAuthHeader(freeId));
    assert.equal(freeRes.status, 403);
    assert.equal(freeRes.body.code, 'WEB_PORTAL_PRO_REQUIRED');

    const proId = new mongoose.Types.ObjectId().toString();
    const proRes = await request(app)
      .get('/api/v1/auth/portal-access')
      .set('Authorization', makeAuthHeader(proId));
    assert.equal(proRes.status, 200);
    assert.equal(proRes.body.data.webPortalAccess, true);
  });

  it('includes runDistanceMeters in weeklyStrip days on GET /api/v1/daily/today', async () => {
    const { Achievement } = await import('../src/models/Achievement.js');
    const { DailyTask } = await import('../src/models/DailyTask.js');
    const { FoodLog } = await import('../src/models/FoodLog.js');
    const { Plan } = await import('../src/models/Plan.js');
    const { TaskVersion } = await import('../src/models/TaskVersion.js');

    const userId = new mongoose.Types.ObjectId();
    const planId = new mongoose.Types.ObjectId();
    const uidStr = userId.toString();

    mock.method(User, 'findById', () => ({
      select: async () => ({
        _id: uidStr,
        email: 'runner@example.com',
        fullName: 'Runner',
        timezone: 'Asia/Kolkata',
        role: 'USER',
      }),
    }));
    mock.method(userRepository, 'findById', async () => ({
      _id: userId,
      fullName: 'Runner',
      email: 'runner@example.com',
      timezone: 'Asia/Kolkata',
    }));
    const { planRepository, taskRepository } = await import(
      '../src/repositories/plan.repository.js'
    );
    const todayIso = DateTime.now().setZone('Asia/Kolkata').toISODate();
    mock.method(planRepository, 'findAllByUser', async () => [
      {
        _id: planId,
        userId,
        name: 'Daily Routine',
        isPersonalRoutine: true,
        startDate: '2026-01-01',
        durationDays: 36500,
        timezone: 'Asia/Kolkata',
        archivedAt: null,
      },
    ]);
    mock.method(taskRepository, 'findTasksByPlan', async () => []);
    mock.method(taskRepository, 'findApplicableVersionsForDate', async () => []);
    mock.method(TaskVersion, 'find', () => ({
      lean: () => ({ exec: async () => [] }),
    }));
    mock.method(DailyTask, 'find', () => ({
      select: () => ({ lean: () => ({ exec: async () => [] }) }),
      lean: () => ({ exec: async () => [] }),
    }));
    mock.method(Achievement, 'find', () => {
      const chain = {
        select: () => chain,
        sort: () => chain,
        limit: () => chain,
        lean: () => ({ exec: async () => [] }),
      };
      return chain;
    });
    mock.method(FoodLog, 'find', () => ({
      select: () => ({ lean: () => ({ exec: async () => [] }) }),
    }));
    mock.method(Run, 'find', () => {
      const chain = {
        select: () => chain,
        sort: () => chain,
        lean: () => ({
          exec: async () => [
            { localDate: todayIso, distanceMeters: 4500, movingSeconds: 1500 },
          ],
        }),
      };
      return chain;
    });
    mock.method(Run, 'findOne', () => {
      const chain = {
        sort: () => chain,
        select: () => chain,
        lean: () => ({ exec: async () => null }),
      };
      return chain;
    });
    mock.method(DailyStepLog, 'findOne', () => ({
      select: () => ({ lean: () => ({ exec: async () => null }) }),
    }));

    const res = await request(app)
      .get(`/api/v1/daily/${todayIso}`)
      .set('Authorization', makeAuthHeader(uidStr));

    assert.equal(res.status, 200);
    const todayEntry = res.body.data.weeklyStrip.find(
      (d) => d.localDate === todayIso
    );
    assert.equal(todayEntry.runDistanceMeters, 4500);
  });
});
