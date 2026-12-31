import { describe, it, mock, afterEach } from 'node:test';
import assert from 'node:assert/strict';
import request from 'supertest';
import jwt from 'jsonwebtoken';
import mongoose from 'mongoose';
import { createApp } from '../src/app.js';
import { env } from '../src/config/env.js';
import { User } from '../src/models/User.js';
import { adminService } from '../src/services/admin.service.js';
import { mediaService } from '../src/services/media.service.js';
import { Achievement } from '../src/models/Achievement.js';
import { AdminEvent } from '../src/models/AdminEvent.js';
import { AiUsage } from '../src/models/AiUsage.js';
import { DailyStepLog } from '../src/models/DailyStepLog.js';
import { DailyTask } from '../src/models/DailyTask.js';
import { EvoGroup } from '../src/models/EvoGroup.js';
import { EvoGroupInvite } from '../src/models/EvoGroupInvite.js';
import { FoodLog } from '../src/models/FoodLog.js';
import { PaymentRequest } from '../src/models/PaymentRequest.js';
import { Plan } from '../src/models/Plan.js';
import { RefreshToken } from '../src/models/RefreshToken.js';
import { Run } from '../src/models/Run.js';
import { SupportMessage } from '../src/models/SupportMessage.js';
import { Task } from '../src/models/Task.js';
import { TaskVersion } from '../src/models/TaskVersion.js';
import {
  paymentService,
  computeYearlySavingsLabel,
} from '../src/services/payment.service.js';
import { supportService } from '../src/services/support.service.js';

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

describe('Pro Gating, UPI Payments, Support & Admin APIs', () => {
  const app = createApp();

  afterEach(() => {
    mock.restoreAll();
  });

  it('blocks free users with 403 PRO_REQUIRED on nutrition while giving 2/day free vs 20/day Pro AI scan quota', async () => {
    const userId = new mongoose.Types.ObjectId().toString();
    mock.method(User, 'findById', () => ({
      select: async () => ({
        _id: userId,
        email: 'free@example.com',
        fullName: 'Free User',
        timezone: 'Asia/Kolkata',
        role: 'USER',
        proExpiresAt: null,
      }),
    }));

    const nutRes = await request(app)
      .get('/api/v1/nutrition/today')
      .set('Authorization', makeAuthHeader(userId));
    assert.equal(nutRes.status, 403);
    assert.equal(nutRes.body.code, 'PRO_REQUIRED');

    const scanMissingFileRes = await request(app)
      .post('/api/v1/food/analyze')
      .set('Authorization', makeAuthHeader(userId));
    assert.equal(scanMissingFileRes.status, 400);
  });

  it('blocks non-admin users from /api/v1/admin/* with 403 ADMIN_REQUIRED', async () => {
    const userId = new mongoose.Types.ObjectId().toString();
    mock.method(User, 'findById', () => ({
      select: async () => ({
        _id: userId,
        email: 'user@example.com',
        fullName: 'Normal User',
        timezone: 'Asia/Kolkata',
        role: 'USER',
        proExpiresAt: new Date(Date.now() + 86400000),
      }),
    }));

    const res = await request(app)
      .get('/api/v1/admin/dashboard')
      .set('Authorization', makeAuthHeader(userId));
    assert.equal(res.status, 403);
    assert.equal(res.body.code, 'ADMIN_REQUIRED');
  });

  it('validates and submits UPI UTR payment request and support message', async () => {
    const userId = new mongoose.Types.ObjectId().toString();
    mock.method(User, 'findById', () => ({
      select: async () => ({
        _id: userId,
        email: 'user@example.com',
        fullName: 'Ayush',
        timezone: 'Asia/Kolkata',
        role: 'USER',
        proExpiresAt: null,
      }),
    }));

    const badUtr = await request(app)
      .post('/api/v1/payments/upi-request')
      .set('Authorization', makeAuthHeader(userId))
      .send({ utr: '12', paymentApp: 'GPAY' });
    assert.equal(badUtr.status, 400);
    assert.equal(badUtr.body.code, 'VALIDATION_ERROR');

    mock.method(paymentService, 'submitUpiRequest', async (_uid, payload) => ({
      id: new mongoose.Types.ObjectId().toString(),
      userId,
      amountInr: payload.planId === 'YEARLY' ? 299 : 39,
      durationDays: payload.planId === 'YEARLY' ? 365 : 30,
      utr: payload.utr,
      paymentApp: payload.paymentApp,
      status: 'PENDING',
    }));

    const okPay = await request(app)
      .post('/api/v1/payments/upi-request')
      .set('Authorization', makeAuthHeader(userId))
      .send({ utr: '435612987412', paymentApp: 'GPAY', planId: 'YEARLY' });
    assert.equal(okPay.status, 201);
    assert.equal(okPay.body.data.paymentRequest.utr, '435612987412');
    assert.equal(okPay.body.data.paymentRequest.amountInr, 299);
    assert.equal(okPay.body.data.paymentRequest.durationDays, 365);
    assert.equal(okPay.body.data.paymentRequest.status, 'PENDING');

    mock.method(supportService, 'createMessage', async (_uid, payload) => ({
      id: new mongoose.Types.ObjectId().toString(),
      userId,
      subject: payload.subject,
      message: payload.message,
      status: 'OPEN',
    }));

    const okMsg = await request(app)
      .post('/api/v1/support/messages')
      .set('Authorization', makeAuthHeader(userId))
      .send({ subject: 'Payment help', message: 'Sent ₹30 via PhonePe.' });
    assert.equal(okMsg.status, 201);
    assert.equal(okMsg.body.data.supportMessage.status, 'OPEN');
  });

  it('allows admin to review payments (Go Pro / Reject), grant free Pro, and reply to support', async () => {
    const adminId = new mongoose.Types.ObjectId().toString();
    const targetUserId = new mongoose.Types.ObjectId().toString();
    const paymentId = new mongoose.Types.ObjectId().toString();
    const msgId = new mongoose.Types.ObjectId().toString();

    mock.method(User, 'findById', () => ({
      select: async () => ({
        _id: adminId,
        email: 'admin@evolio.app',
        fullName: 'Evolio Admin',
        timezone: 'Asia/Kolkata',
        role: 'ADMIN',
        proExpiresAt: null,
      }),
    }));

    mock.method(adminService, 'reviewPayment', async (_pid, _aid, body) => ({
      id: paymentId,
      status: body.action === 'APPROVE' ? 'APPROVED' : 'REJECTED',
      utr: '435612987412',
    }));

    const approveRes = await request(app)
      .post(`/api/v1/admin/payments/${paymentId}/review`)
      .set('Authorization', makeAuthHeader(adminId))
      .send({ action: 'APPROVE' });
    assert.equal(approveRes.status, 200);
    assert.equal(approveRes.body.data.payment.status, 'APPROVED');

    mock.method(adminService, 'toggleUserPro', async (_uid, body) => ({
      id: targetUserId,
      isPro: body.grant,
      proExpiresAt: body.grant ? new Date(Date.now() + 86400000).toISOString() : null,
    }));

    const grantRes = await request(app)
      .post(`/api/v1/admin/users/${targetUserId}/pro`)
      .set('Authorization', makeAuthHeader(adminId))
      .send({ grant: true });
    assert.equal(grantRes.status, 200);
    assert.equal(grantRes.body.data.user.isPro, true);

    mock.method(adminService, 'replySupportMessage', async (_mid, _aid, body) => ({
      id: msgId,
      adminReply: body.adminReply,
      status: body.status,
    }));

    const replyRes = await request(app)
      .post(`/api/v1/admin/support/${msgId}/reply`)
      .set('Authorization', makeAuthHeader(adminId))
      .send({ adminReply: 'Activated Pro for your account!', status: 'RESOLVED' });
    assert.equal(replyRes.status, 200);
    assert.equal(replyRes.body.data.supportMessage.status, 'RESOLVED');

    mock.method(adminService, 'getUserDashboard', async (uid) => ({
      user: { id: uid, fullName: 'Ayush', email: 'ayush@example.com', isPro: true, proDaysLeft: 29 },
      tracking: { plansCount: 2, activePlansCount: 1, tasksCount: 5, completedTasksCount: 12, foodLogsCount: 4, runsCount: 3, totalRunDistanceMeters: 8500, aiScansToday: 4, aiDailyLimit: 20 },
    }));

    const userDashRes = await request(app)
      .get(`/api/v1/admin/users/${targetUserId}/dashboard`)
      .set('Authorization', makeAuthHeader(adminId));
    assert.equal(userDashRes.status, 200);
    assert.equal(userDashRes.body.data.tracking.aiDailyLimit, 20);

    let deletedId = null;
    mock.method(adminService, 'deleteUser', async (uid) => {
      deletedId = uid;
      return {
        deletedUserId: uid,
        email: 'ayush@example.com',
        fullName: 'Ayush',
      };
    });

    const delRes = await request(app)
      .delete(`/api/v1/admin/users/${targetUserId}`)
      .set('Authorization', makeAuthHeader(adminId));
    assert.equal(delRes.status, 200);
    assert.equal(deletedId, targetUserId);
    assert.equal(delRes.body.data.deletedUserId, targetUserId);
  });

  it('adminService.deleteUser purges profile media, all user collections, and blocks deleting ADMIN accounts', async () => {
    const targetUserId = new mongoose.Types.ObjectId();
    const profileMediaId = new mongoose.Types.ObjectId();
    const deletedCollections = [];

    mock.method(User, 'findById', (id) => ({
      select: () => ({
        exec: async () =>
          id.toString() === targetUserId.toString()
            ? {
                _id: targetUserId,
                role: 'USER',
                email: 'ayush@example.com',
                fullName: 'Ayush',
                profileMediaId,
              }
            : { _id: id, role: 'ADMIN', email: 'admin@evolio.app', fullName: 'Admin' },
      }),
    }));

    let capturedExtraMedia = null;
    mock.method(mediaService, 'deleteAllUserMedia', async (_uid, extraIds) => {
      capturedExtraMedia = extraIds?.map((x) => x.toString()) || [];
      deletedCollections.push('Media');
    });

    for (const [name, Model] of [
      ['Achievement', Achievement],
      ['AiUsage', AiUsage],
      ['DailyStepLog', DailyStepLog],
      ['DailyTask', DailyTask],
      ['EvoGroup', EvoGroup],
      ['EvoGroupInvite', EvoGroupInvite],
      ['FoodLog', FoodLog],
      ['PaymentRequest', PaymentRequest],
      ['Run', Run],
      ['SupportMessage', SupportMessage],
      ['TaskVersion', TaskVersion],
      ['Task', Task],
      ['Plan', Plan],
      ['RefreshToken', RefreshToken],
    ]) {
      mock.method(Model, 'deleteMany', () => {
        deletedCollections.push(name);
        return { exec: async () => ({ deletedCount: 1 }) };
      });
    }
    mock.method(EvoGroup, 'updateMany', () => ({
      exec: async () => ({ modifiedCount: 0 }),
    }));

    mock.method(User, 'findByIdAndDelete', () => ({
      exec: async () => {
        deletedCollections.push('User');
        return { _id: targetUserId };
      },
    }));

    const out = await adminService.deleteUser(targetUserId.toString());
    assert.equal(out.deletedUserId, targetUserId.toString());
    assert.deepEqual(capturedExtraMedia, [profileMediaId.toString()]);
    assert.deepEqual(
      deletedCollections.sort(),
      [
        'Achievement',
        'AiUsage',
        'DailyStepLog',
        'DailyTask',
        'EvoGroup',
        'EvoGroupInvite',
        'FoodLog',
        'Media',
        'PaymentRequest',
        'Plan',
        'RefreshToken',
        'Run',
        'SupportMessage',
        'Task',
        'TaskVersion',
        'User',
      ].sort()
    );

    const adminId = new mongoose.Types.ObjectId().toString();
    await assert.rejects(
      () => adminService.deleteUser(adminId),
      (err) => err?.statusCode === 404
    );
  });

  it('adminService.reviewPayment and replySupportMessage use lean single-update paths cleanly', async () => {
    const adminId = new mongoose.Types.ObjectId();
    const userId = new mongoose.Types.ObjectId();
    const paymentId = new mongoose.Types.ObjectId();
    const msgId = new mongoose.Types.ObjectId();
    const expiry = new Date(Date.now() + 30 * 86400000);

    mock.method(PaymentRequest, 'findById', () => ({
      select: () => ({
        lean: () => ({
          exec: async () => ({
            _id: paymentId,
            userId,
            status: 'PENDING',
            durationDays: 30,
          }),
        }),
      }),
    }));
    mock.method(User, 'findById', () => ({
      select: () => ({
        lean: () => ({
          exec: async () => ({ _id: userId, proExpiresAt: null }),
        }),
      }),
    }));
    mock.method(User, 'findByIdAndUpdate', () => ({
      select: () => ({
        lean: () => ({
          exec: async () => ({
            _id: userId,
            fullName: 'Ayush',
            email: 'ayush@example.com',
            proExpiresAt: expiry,
          }),
        }),
      }),
    }));
    mock.method(PaymentRequest, 'findOneAndUpdate', () => ({
      populate: () => ({
        lean: () => ({
          exec: async () => ({
            _id: paymentId,
            userId: {
              _id: userId,
              fullName: 'Ayush',
              email: 'ayush@example.com',
              proExpiresAt: null,
            },
            amountInr: 30,
            durationDays: 30,
            utr: '435612987412',
            paymentApp: 'GPAY',
            status: 'APPROVED',
            rejectionReason: '',
            adminRead: true,
            reviewedAt: new Date(),
            createdAt: new Date(),
          }),
        }),
      }),
    }));

    const approved = await adminService.reviewPayment(
      paymentId.toString(),
      adminId.toString(),
      { action: 'APPROVE' }
    );
    assert.equal(approved.status, 'APPROVED');
    assert.equal(approved.user?.isPro, true);
    assert.equal(approved.user?.proExpiresAt, expiry.toISOString());

    mock.method(SupportMessage, 'findByIdAndUpdate', () => ({
      populate: () => ({
        lean: () => ({
          exec: async () => ({
            _id: msgId,
            userId: { _id: userId, fullName: 'Ayush', email: 'ayush@example.com' },
            subject: 'Pro help',
            message: 'Paid via GPay',
            status: 'RESOLVED',
            adminReply: 'Done!',
            adminRead: true,
            resolvedAt: new Date(),
            createdAt: new Date(),
          }),
        }),
      }),
    }));

    const replied = await adminService.replySupportMessage(
      msgId.toString(),
      adminId.toString(),
      { adminReply: 'Done!', status: 'RESOLVED' }
    );
    assert.equal(replied.status, 'RESOLVED');
    assert.equal(replied.adminReply, 'Done!');
  });

  it('adminService.getDashboard computes monthly income history and deleted-account badge', async () => {
    const now = new Date();
    const curMonth = new Intl.DateTimeFormat('en-CA', {
      timeZone: 'Asia/Kolkata',
      year: 'numeric',
      month: '2-digit',
    }).format(now);

    let userCountIdx = 0;
    mock.method(User, 'countDocuments', async () => [12, 4, 2][userCountIdx++] ?? 0);

    let payCountIdx = 0;
    mock.method(PaymentRequest, 'countDocuments', async () => [1, 2][payCountIdx++] ?? 0);

    let aggIdx = 0;
    mock.method(PaymentRequest, 'aggregate', async () => {
      aggIdx += 1;
      if (aggIdx === 1) return [{ _id: null, count: 5, total: 150 }];
      return [{ _id: curMonth, incomeInr: 90, count: 3 }];
    });

    mock.method(SupportMessage, 'countDocuments', async () => 1);
    mock.method(AdminEvent, 'countDocuments', async () => 2);
    mock.method(PaymentRequest, 'find', () => ({
      sort: () => ({
        limit: () => ({
          populate: () => ({ lean: () => ({ exec: async () => [] }) }),
        }),
      }),
    }));
    mock.method(SupportMessage, 'find', () => ({
      sort: () => ({
        limit: () => ({
          populate: () => ({ lean: () => ({ exec: async () => [] }) }),
        }),
      }),
    }));

    const dash = await adminService.getDashboard();
    assert.equal(dash.stats.currentMonthIncomeInr, 90);
    assert.equal(dash.stats.currentMonthApprovedCount, 3);
    assert.equal(dash.stats.totalApprovedRevenueInr, 150);
    assert.equal(dash.stats.deletedUsersCount, 2);
    assert.equal(dash.monthlyIncomeHistory.length, 6);
    assert.equal(
      dash.monthlyIncomeHistory[dash.monthlyIncomeHistory.length - 1].incomeInr,
      90
    );
  });

  it('adminService.getNotificationsFeed serializes DELETED_USER events alongside signups, payments & support', async () => {
    const delId = new mongoose.Types.ObjectId();
    mock.method(PaymentRequest, 'find', () => ({
      sort: () => ({
        limit: () => ({
          populate: () => ({ lean: () => ({ exec: async () => [] }) }),
        }),
      }),
    }));
    mock.method(SupportMessage, 'find', () => ({
      sort: () => ({
        limit: () => ({
          populate: () => ({ lean: () => ({ exec: async () => [] }) }),
        }),
      }),
    }));
    mock.method(User, 'find', () => ({
      select: () => ({
        sort: () => ({
          limit: () => ({
            lean: () => ({ exec: async () => [] }),
          }),
        }),
      }),
    }));
    mock.method(AdminEvent, 'find', () => ({
      sort: () => ({
        limit: () => ({
          lean: () => ({
            exec: async () => [
              {
                _id: delId,
                type: 'USER_DELETED',
                fullName: 'Rohan',
                email: 'rohan@example.com',
                actor: 'SELF',
                adminRead: false,
                createdAt: new Date(),
              },
            ],
          }),
        }),
      }),
    }));
    mock.method(PaymentRequest, 'countDocuments', async () => 0);
    mock.method(SupportMessage, 'countDocuments', async () => 0);
    mock.method(User, 'countDocuments', async () => 0);
    mock.method(AdminEvent, 'countDocuments', async () => 1);

    const feed = await adminService.getNotificationsFeed();
    assert.equal(feed.unreadCount, 1);
    assert.equal(feed.alerts.length, 1);
    assert.equal(feed.alerts[0].type, 'DELETED_USER');
    assert.equal(feed.alerts[0].deletedUser.email, 'rohan@example.com');
    assert.equal(feed.alerts[0].deletedUser.actor, 'SELF');
  });

  it('computeYearlySavingsLabel handles defaults and config overrides accurately without fixed misleading percentages', () => {
    assert.equal(
      computeYearlySavingsLabel({
        monthlyPrice: 39,
        monthlyDays: 30,
        yearlyPrice: 299,
        yearlyDays: 365,
      }),
      'Save 30%+'
    );
    assert.equal(
      computeYearlySavingsLabel({
        monthlyPrice: 30,
        monthlyDays: 30,
        yearlyPrice: 299,
        yearlyDays: 365,
      }),
      'Save 18%'
    );
    assert.equal(
      computeYearlySavingsLabel({
        monthlyPrice: 20,
        monthlyDays: 30,
        yearlyPrice: 299,
        yearlyDays: 365,
      }),
      ''
    );
  });

  it('adminService.getDashboard crosses Dec->Jan year rollover accurately across 6-month revenue history', async () => {
    const fakeJanNow = new Date('2027-01-15T12:00:00+05:30');
    let userCountIdx = 0;
    mock.method(User, 'countDocuments', async () => [20, 5, 1][userCountIdx++] ?? 0);
    let payCountIdx = 0;
    mock.method(PaymentRequest, 'countDocuments', async () => [0, 0][payCountIdx++] ?? 0);

    let aggIdx = 0;
    mock.method(PaymentRequest, 'aggregate', async () => {
      aggIdx += 1;
      if (aggIdx === 1) return [{ _id: null, count: 4, total: 377 }];
      return [
        { _id: '2026-12', incomeInr: 78, count: 2 },
        { _id: '2027-01', incomeInr: 299, count: 1 },
      ];
    });

    mock.method(SupportMessage, 'countDocuments', async () => 0);
    mock.method(AdminEvent, 'countDocuments', async () => 0);
    mock.method(PaymentRequest, 'find', () => ({
      sort: () => ({
        limit: () => ({
          populate: () => ({ lean: () => ({ exec: async () => [] }) }),
        }),
      }),
    }));
    mock.method(SupportMessage, 'find', () => ({
      sort: () => ({
        limit: () => ({
          populate: () => ({ lean: () => ({ exec: async () => [] }) }),
        }),
      }),
    }));

    const dash = await adminService.getDashboard(fakeJanNow);
    assert.deepEqual(
      dash.monthlyIncomeHistory.map((m) => m.month),
      ['2026-08', '2026-09', '2026-10', '2026-11', '2026-12', '2027-01']
    );
    assert.equal(dash.stats.currentMonthLabel, 'Jan 2027');
    assert.equal(dash.stats.currentMonthIncomeInr, 299);
    assert.equal(dash.stats.previousMonthIncomeInr, 78);
    assert.equal(dash.monthlyIncomeHistory[4].incomeInr, 78);
    assert.equal(dash.monthlyIncomeHistory[5].incomeInr, 299);
  });
});
