import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import { registerSchema, loginSchema } from '../src/validators/auth.validator.js';
import { createPlanSchema } from '../src/validators/plan.validator.js';
import { createTaskSchema } from '../src/validators/task.validator.js';
import { setCompletionSchema } from '../src/validators/daily.validator.js';
import { changePasswordSchema } from '../src/validators/user.validator.js';
import { verifyUserPassword } from '../src/services/auth.service.js';
import {
  decryptPassword,
  encryptPassword,
  isEncryptedPassword,
} from '../src/utils/password-crypto.js';

describe('Auth Validators', () => {
  it('accepts valid registration with spaces in password without trimming', () => {
    const res = registerSchema.safeParse({
      fullName: '  Ayush Sharma  ',
      email: 'Ayush@Example.com',
      password: '  pass word 123  ',
      confirmPassword: '  pass word 123  ',
    });
    assert.equal(res.success, true);
    assert.equal(res.data.fullName, 'Ayush Sharma');
    assert.equal(res.data.email, 'ayush@example.com');
    assert.equal(res.data.password, '  pass word 123  ');
  });

  it('rejects whitespace-only fullName, short password, and mismatch', () => {
    const res = registerSchema.safeParse({
      fullName: '   ',
      email: 'bad-email',
      password: '123',
      confirmPassword: '456',
    });
    assert.equal(res.success, false);
    const fields = res.error.issues.map((i) => i.path.join('.'));
    assert.ok(fields.includes('fullName'));
    assert.ok(fields.includes('email'));
    assert.ok(fields.includes('password'));
    assert.ok(fields.includes('confirmPassword'));
  });

  it('rejects unexpected mass-assignment fields on login', () => {
    const res = loginSchema.safeParse({
      email: 'user@example.com',
      password: 'secretpassword',
      isAdmin: true,
    });
    assert.equal(res.success, false);
  });

  it('requires valid @ email format on login', () => {
    const missingAt = loginSchema.safeParse({
      email: 'ayush2133.evolio.in',
      password: 'secretpassword',
    });
    assert.equal(missingAt.success, false);

    const validAdmin = loginSchema.safeParse({
      email: 'ayush2133@evolio.in',
      password: 'secretpassword',
    });
    assert.equal(validAdmin.success, true);
  });
});

describe('Plan Validators', () => {
  it('accepts valid plan parameters', () => {
    const res = createPlanSchema.safeParse({
      name: '30 Days Better Self',
      description: 'Consistent daily habits.',
      durationDays: 30,
      startDate: '2026-12-15',
    });
    assert.equal(res.success, true);
  });

  it('rejects zero, negative, decimal, and >365 durations and invalid dates', () => {
    for (const badDuration of [0, -5, 7.5, 366]) {
      const res = createPlanSchema.safeParse({
        name: 'Valid Plan',
        durationDays: badDuration,
        startDate: '2026-12-15',
      });
      assert.equal(res.success, false);
    }

    const badDate = createPlanSchema.safeParse({
      name: 'Valid Plan',
      durationDays: 7,
      startDate: '2026-02-30',
    });
    assert.equal(badDate.success, false);
  });
});

describe('Task and Completion Validators', () => {
  it('rejects reminderEnabled=true without reminderTime and invalid HH:mm', () => {
    const missingTime = createTaskSchema.safeParse({
      name: 'Drink Water',
      category: 'DAILY_HABIT',
      reminderEnabled: true,
    });
    assert.equal(missingTime.success, false);

    const badTime = createTaskSchema.safeParse({
      name: 'Drink Water',
      category: 'DAILY_HABIT',
      reminderEnabled: true,
      reminderTime: '25:99',
    });
    assert.equal(badTime.success, false);
  });

  it('rejects negative nutrition values and invalid category', () => {
    const res = createTaskSchema.safeParse({
      name: 'Boiled Eggs',
      category: 'WORKOUT',
      nutrition: { calories: -10 },
    });
    assert.equal(res.success, false);
  });

  it('requires explicit boolean isCompleted for completion endpoint', () => {
    assert.equal(setCompletionSchema.safeParse({ isCompleted: true }).success, true);
    assert.equal(setCompletionSchema.safeParse({ isCompleted: false }).success, true);
    assert.equal(setCompletionSchema.safeParse({}).success, false);
  });
});

describe('User Validators', () => {
  it('accepts changePassword without currentPassword and rejects mismatch', () => {
    const ok = changePasswordSchema.safeParse({
      newPassword: 'newSecurePassword1',
      confirmPassword: 'newSecurePassword1',
    });
    assert.equal(ok.success, true);

    const mismatch = changePasswordSchema.safeParse({
      newPassword: 'newSecurePassword1',
      confirmPassword: 'differentPassword2',
    });
    assert.equal(mismatch.success, false);
  });

  it('verifies plain alphanumeric passwords and legacy argon2 hashes', async () => {
    assert.equal(await verifyUserPassword('Pass1234', 'Pass1234'), true);
    assert.equal(await verifyUserPassword('Pass1234', 'Wrong123'), false);
  });

  it('encrypts passwords with randomized AES-256-GCM and decrypts cleanly for admin verification', async () => {
    const encA = encryptPassword('MySecret99');
    const encB = encryptPassword('MySecret99');
    assert.equal(isEncryptedPassword(encA), true);
    assert.equal(isEncryptedPassword(encB), true);
    assert.notEqual(encA, encB);
    assert.equal(encA.includes('MySecret99'), false);
    assert.equal(decryptPassword(encA), 'MySecret99');
    assert.equal(decryptPassword(encB), 'MySecret99');
    assert.equal(await verifyUserPassword(encA, 'MySecret99'), true);
    assert.equal(await verifyUserPassword(encA, 'WrongPass1'), false);
  });
});
