import { describe, it, mock, afterEach } from 'node:test';
import assert from 'node:assert/strict';
import request from 'supertest';
import jwt from 'jsonwebtoken';
import mongoose from 'mongoose';
import { createApp } from '../src/app.js';
import vercelHandler from '../api/index.js';
import { env } from '../src/config/env.js';
import { User } from '../src/models/User.js';
import { authService } from '../src/services/auth.service.js';
import { planService } from '../src/services/plan.service.js';
import { UnauthorizedError } from '../src/utils/errors.js';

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

describe('Express REST API Integration', () => {
  const app = createApp();

  afterEach(() => {
    mock.restoreAll();
  });

  it('GET /api/v1/health returns service metadata', async () => {
    const res = await request(app).get('/api/v1/health');
    assert.equal(res.status, 200);
    assert.equal(res.body.success, true);
    assert.equal(res.body.data.service, 'evolio-backend');
  });

  it('GET /healthz and /api/v1/keep-alive return fast cronjob keep-alive status', async () => {
    const rootPing = await request(app).get('/healthz');
    assert.equal(rootPing.status, 200);
    assert.equal(rootPing.body.success, true);
    assert.equal(rootPing.body.status, 'ok');

    const apiPing = await request(app).get('/api/v1/keep-alive');
    assert.equal(apiPing.status, 200);
    assert.equal(apiPing.body.success, true);
    assert.equal(apiPing.body.service, 'evolio-backend');
  });

  it('POST /api/v1/auth/register returns field-level validation errors for invalid input', async () => {
    const res = await request(app).post('/api/v1/auth/register').send({
      fullName: ' ',
      email: 'invalid',
      password: 'short',
      confirmPassword: 'other',
    });
    assert.equal(res.status, 400);
    assert.equal(res.body.success, false);
    assert.equal(res.body.code, 'VALIDATION_ERROR');
    assert.ok(Array.isArray(res.body.errors));
    assert.ok(res.body.errors.length >= 3);
  });

  it('POST /api/v1/auth/login returns generic 401 on invalid credentials', async () => {
    mock.method(authService, 'login', async () => {
      throw new UnauthorizedError('Invalid email or password.', 'INVALID_CREDENTIALS');
    });

    const res = await request(app).post('/api/v1/auth/login').send({
      email: 'ayush@example.com',
      password: 'wrongpassword',
    });
    assert.equal(res.status, 401);
    assert.equal(res.body.success, false);
    assert.equal(res.body.code, 'INVALID_CREDENTIALS');
  });

  it('blocks unauthenticated requests to private routes', async () => {
    const res = await request(app).get('/api/v1/plans');
    assert.equal(res.status, 401);
    assert.equal(res.body.code, 'UNAUTHORIZED');
  });

  it('rejects invalid ObjectId params and unexpected userId on plan creation', async () => {
    const userId = new mongoose.Types.ObjectId().toString();
    mock.method(User, 'findById', () => ({
      select: () =>
        Promise.resolve({
          _id: userId,
          email: 'ayush@example.com',
          fullName: 'Ayush',
          timezone: 'Asia/Kolkata',
        }),
    }));

    const badIdRes = await request(app)
      .get('/api/v1/plans/not-an-object-id')
      .set('Authorization', makeAuthHeader(userId));
    assert.equal(badIdRes.status, 400);
    assert.equal(badIdRes.body.code, 'VALIDATION_ERROR');

    const extraFieldRes = await request(app)
      .post('/api/v1/plans')
      .set('Authorization', makeAuthHeader(userId))
      .send({
        name: 'Better Self',
        durationDays: 30,
        startDate: '2026-12-15',
        userId: 'spoofed-id',
      });
    assert.equal(extraFieldRes.status, 400);
    assert.equal(extraFieldRes.body.code, 'VALIDATION_ERROR');
  });

  it('creates a plan cleanly when authenticated and validated', async () => {
    const userId = new mongoose.Types.ObjectId().toString();
    mock.method(User, 'findById', () => ({
      select: () =>
        Promise.resolve({
          _id: userId,
          email: 'ayush@example.com',
          fullName: 'Ayush',
          timezone: 'Asia/Kolkata',
        }),
    }));
    mock.method(planService, 'createPlan', async (_uid, _tz, payload) => ({
      id: new mongoose.Types.ObjectId().toString(),
      name: payload.name,
      durationDays: payload.durationDays,
      startDate: payload.startDate,
      endDate: '2027-01-13',
      status: 'UPCOMING',
    }));

    const res = await request(app)
      .post('/api/v1/plans')
      .set('Authorization', makeAuthHeader(userId))
      .send({
        name: '30 Days Better Self',
        durationDays: 30,
        startDate: '2026-12-15',
      });
    assert.equal(res.status, 201);
    assert.equal(res.body.success, true);
    assert.equal(res.body.data.plan.name, '30 Days Better Self');
  });

  it('rejects unsupported file types on media upload', async () => {
    const userId = new mongoose.Types.ObjectId().toString();
    mock.method(User, 'findById', () => ({
      select: () =>
        Promise.resolve({
          _id: userId,
          email: 'ayush@example.com',
          fullName: 'Ayush',
          timezone: 'Asia/Kolkata',
        }),
    }));

    const res = await request(app)
      .post('/api/v1/media/upload')
      .set('Authorization', makeAuthHeader(userId))
      .attach('image', Buffer.from('plain text'), {
        filename: 'test.txt',
        contentType: 'text/plain',
      });

    assert.equal(res.status, 400);
    assert.equal(res.body.code, 'VALIDATION_ERROR');
  });

  it('GET / serves JSON to API clients and Vercel Analytics + Speed Insights HTML to browsers', async () => {
    const jsonRes = await request(app)
      .get('/')
      .set('Accept', 'application/json');
    assert.equal(jsonRes.status, 200);
    assert.equal(jsonRes.body.success, true);

    const htmlRes = await request(app)
      .get('/')
      .set('Accept', 'text/html');
    assert.equal(htmlRes.status, 200);
    assert.match(htmlRes.headers['content-type'], /text\/html/);
    assert.match(htmlRes.text, /\/_vercel\/insights\/script\.js/);
    assert.match(htmlRes.text, /\/_vercel\/speed-insights\/script\.js/);
  });

  it('dispatches Express routes through Vercel serverless handler', async () => {
    const prevMongo = env.MONGODB_URI;
    env.MONGODB_URI = 'mongodb://127.0.0.1:27017/evolio_test';
    mock.method(mongoose, 'connect', async () => mongoose.connection);
    mock.method(authService, 'ensureAdminUser', async () => null);

    try {
      const res = await request((req, res) => vercelHandler(req, res)).get(
        '/api/v1/health'
      );
      assert.equal(res.status, 200);
      assert.equal(res.body.success, true);
      assert.equal(res.body.data.service, 'evolio-backend');
    } finally {
      env.MONGODB_URI = prevMongo;
    }
  });
});
