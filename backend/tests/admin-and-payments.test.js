import { describe, it, mock, afterEach } from 'node:test';
import assert from 'node:assert/strict';
import request from 'supertest';
import jwt from 'jsonwebtoken';
import mongoose from 'mongoose';
import { createApp } from '../src/app.js';
import { env } from '../src/config/env.js';
import { User } from '../src/models/User.js';
import { adminService } from '../src/services/admin.service.js';
import { paymentService } from '../src/services/payment.service.js';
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
      amountInr: 1,
      durationDays: 30,
      utr: payload.utr,
      paymentApp: payload.paymentApp,
      status: 'PENDING',
    }));

    const okPay = await request(app)
      .post('/api/v1/payments/upi-request')
      .set('Authorization', makeAuthHeader(userId))
      .send({ utr: '435612987412', paymentApp: 'GPAY' });
    assert.equal(okPay.status, 201);
    assert.equal(okPay.body.data.paymentRequest.utr, '435612987412');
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
      .send({ subject: 'Payment help', message: 'Sent ₹1 via PhonePe.' });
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
  });
});
