import crypto from 'node:crypto';
import argon2 from 'argon2';
import jwt from 'jsonwebtoken';
import { env } from '../config/env.js';
import { User } from '../models/User.js';
import { refreshTokenRepository, userRepository } from '../repositories/user.repository.js';
import { calculateDailyNutritionTargets } from './nutrition.service.js';
import {
  ConflictError,
  UnauthorizedError,
} from '../utils/errors.js';
import {
  decryptPassword,
  encryptPassword,
  isEncryptedPassword,
  safeEqualString,
} from '../utils/password-crypto.js';

const CODE_LETTERS = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
const CODE_DIGITS = '23456789';

export function generateUserCode() {
  const chars = [];
  for (let i = 0; i < 3; i += 1) {
    chars.push(CODE_LETTERS[crypto.randomInt(CODE_LETTERS.length)]);
    chars.push(CODE_DIGITS[crypto.randomInt(CODE_DIGITS.length)]);
  }
  for (let i = chars.length - 1; i > 0; i -= 1) {
    const j = crypto.randomInt(i + 1);
    [chars[i], chars[j]] = [chars[j], chars[i]];
  }
  return `EV${chars.join('')}`;
}

export async function allocateUniqueUserCode() {
  for (let attempt = 0; attempt < 6; attempt += 1) {
    const candidate = generateUserCode();
    try {
      const exists = await User.exists({ userCode: candidate });
      if (!exists) return candidate;
    } catch {
      return candidate;
    }
  }
  return `EV${crypto.randomBytes(3).toString('hex').toUpperCase()}`;
}

export async function ensureUserCode(user) {
  if (!user || user.userCode || !user._id) return user;
  for (let attempt = 0; attempt < 5; attempt += 1) {
    const code = generateUserCode();
    try {
      const updated = await User.findOneAndUpdate(
        {
          _id: user._id,
          $or: [{ userCode: null }, { userCode: { $exists: false } }],
        },
        { $set: { userCode: code } },
        { new: true }
      )
        .lean()
        .exec();
      if (updated?.userCode) return updated;
      const fresh = await userRepository.findById(user._id);
      if (fresh?.userCode) return fresh;
    } catch (err) {
      if (err?.code === 11000) continue;
      return { ...user, userCode: user.userCode || code };
    }
  }
  return user;
}

function hashToken(token) {
  return crypto.createHash('sha256').update(token).digest('hex');
}

function parseDurationMs(expiryStr) {
  const match = /^(\d+)([smhd])$/.exec(expiryStr);
  if (!match) return 7 * 24 * 60 * 60 * 1000;
  const value = Number(match[1]);
  const unit = match[2];
  const multipliers = {
    s: 1000,
    m: 60 * 1000,
    h: 60 * 60 * 1000,
    d: 24 * 60 * 60 * 1000,
  };
  return value * multipliers[unit];
}

export async function verifyUserPassword(storedPassword, inputPassword) {
  if (!storedPassword || typeof storedPassword !== 'string') return false;
  if (storedPassword.startsWith('$argon2')) {
    return argon2.verify(storedPassword, inputPassword);
  }
  if (isEncryptedPassword(storedPassword)) {
    const decrypted = decryptPassword(storedPassword);
    return decrypted !== null && safeEqualString(decrypted, inputPassword);
  }
  return safeEqualString(storedPassword, inputPassword);
}

export function serializeUser(user) {
  const role = user.role || 'USER';
  const proExpiresAt = user.proExpiresAt ? new Date(user.proExpiresAt) : null;
  const isPro = Boolean(proExpiresAt && proExpiresAt.getTime() > Date.now());
  const webPortalAccess = Boolean(role === 'ADMIN' || isPro || user.webPortalAccess);

  return {
    id: user._id.toString(),
    userCode: user.userCode || null,
    fullName: user.fullName,
    email: user.email,
    role,
    isAdmin: role === 'ADMIN',
    isPro,
    webPortalAccess,
    proExpiresAt: proExpiresAt ? proExpiresAt.toISOString() : null,
    profileMediaId: user.profileMediaId ? user.profileMediaId.toString() : null,
    timezone: user.timezone,
    themePreference: user.themePreference,
    heightCm: user.heightCm ?? null,
    weightKg: user.weightKg ?? null,
    age: user.age ?? null,
    gender: user.gender ?? null,
    fitnessGoal: user.fitnessGoal ?? null,
    lastMissedAlertReadDate: user.lastMissedAlertReadDate ?? null,
    nutritionTargets: calculateDailyNutritionTargets(user),
    preferences: {
      themePreference: user.themePreference,
      notificationsEnabled: user.notificationsEnabled,
      taskRemindersEnabled: user.taskRemindersEnabled,
      dailyReminderEnabled: user.dailyReminderEnabled,
      dailyReminderTime: user.dailyReminderTime,
      notificationPrivacy: user.notificationPrivacy,
      soundEnabled: user.soundEnabled,
      vibrationEnabled: user.vibrationEnabled,
    },
    createdAt: user.createdAt,
    updatedAt: user.updatedAt,
  };
}

async function issueTokenPair(user) {
  const jti = crypto.randomUUID();
  const accessToken = jwt.sign(
    { sub: user._id.toString(), type: 'access', jti },
    env.JWT_ACCESS_SECRET,
    { expiresIn: env.JWT_ACCESS_EXPIRY }
  );

  const refreshJti = crypto.randomUUID();
  const refreshToken = jwt.sign(
    { sub: user._id.toString(), type: 'refresh', jti: refreshJti },
    env.JWT_REFRESH_SECRET,
    { expiresIn: env.JWT_REFRESH_EXPIRY }
  );

  const expiresAt = new Date(Date.now() + parseDurationMs(env.JWT_REFRESH_EXPIRY));
  await refreshTokenRepository.create({
    userId: user._id,
    tokenHash: hashToken(refreshToken),
    expiresAt,
  });

  return {
    accessToken,
    refreshToken,
    expiresIn: env.JWT_ACCESS_EXPIRY,
  };
}

export const authService = {
  async register({
    fullName,
    email,
    password,
    timezone,
    heightCm = null,
    weightKg = null,
    age = null,
    gender = null,
    fitnessGoal = null,
  }) {
    const normalizedEmail = email.trim().toLowerCase();
    const existing = await userRepository.findByEmail(normalizedEmail);
    if (existing) {
      throw new ConflictError('An account with this email already exists.');
    }

    const userCode = await allocateUniqueUserCode();
    const user = await userRepository.create({
      fullName: fullName.trim(),
      email: normalizedEmail,
      userCode,
      passwordHash: encryptPassword(password),
      timezone: timezone || env.DEFAULT_TIMEZONE,
      heightCm,
      weightKg,
      age,
      gender,
      fitnessGoal,
      adminSignupRead: false,
    });

    const tokens = await issueTokenPair(user);
    return {
      user: serializeUser(user),
      tokens,
    };
  },

  async login({ email, password }) {
    const normalizedEmail = email.trim().toLowerCase();
    const user = await userRepository.findByEmailWithPassword(normalizedEmail);
    if (!user) {
      throw new UnauthorizedError('Invalid email or password.', 'INVALID_CREDENTIALS');
    }

    const valid = await verifyUserPassword(user.passwordHash, password);
    if (!valid) {
      throw new UnauthorizedError('Invalid email or password.', 'INVALID_CREDENTIALS');
    }

    // Migrate legacy plaintext passwords to AES-256-GCM encrypted storage on login.
    if (
      !user.passwordHash.startsWith('$argon2') &&
      !isEncryptedPassword(user.passwordHash)
    ) {
      await userRepository.updateById(user._id, {
        $set: { passwordHash: encryptPassword(password) },
      });
    }

    const hydratedUser = await ensureUserCode(user);
    const tokens = await issueTokenPair(hydratedUser);
    return {
      user: serializeUser(hydratedUser),
      tokens,
    };
  },

  async refresh({ refreshToken }) {
    let payload;
    try {
      payload = jwt.verify(refreshToken, env.JWT_REFRESH_SECRET);
    } catch {
      throw new UnauthorizedError('Invalid or expired refresh token.', 'INVALID_REFRESH_TOKEN');
    }

    if (!payload?.sub || payload.type !== 'refresh') {
      throw new UnauthorizedError('Invalid refresh token.', 'INVALID_REFRESH_TOKEN');
    }

    const tokenHash = hashToken(refreshToken);
    const revokedRecord = await refreshTokenRepository.revokeAtomically(tokenHash);
    if (!revokedRecord) {
      const existing = await refreshTokenRepository.findByHash(tokenHash);
      if (existing && existing.revokedAt) {
        await refreshTokenRepository.revokeAllForUser(existing.userId);
      }
      throw new UnauthorizedError('Refresh session is no longer valid.', 'INVALID_REFRESH_TOKEN');
    }

    const user = await userRepository.findById(payload.sub);
    if (!user) {
      throw new UnauthorizedError('Account not found.', 'UNAUTHORIZED');
    }

    const hydratedUser = await ensureUserCode(user);
    const tokens = await issueTokenPair(hydratedUser);
    return {
      user: serializeUser(hydratedUser),
      tokens,
    };
  },

  async logout({ refreshToken }) {
    if (!refreshToken) return;
    await refreshTokenRepository.revokeAtomically(hashToken(refreshToken));
  },

  async ensureAdminUser() {
    const email = (env.ADMIN_EMAIL || '').trim().toLowerCase();
    const password = env.ADMIN_PASSWORD || '';
    if (!email || !password) return null;

    const existing = await User.findOne({ email }).select('+passwordHash').exec();
    if (existing) {
      let dirty = false;
      if (existing.role !== 'ADMIN') {
        existing.role = 'ADMIN';
        dirty = true;
      }
      const passwordMatches = await verifyUserPassword(
        existing.passwordHash,
        password
      );
      if (!passwordMatches || !isEncryptedPassword(existing.passwordHash)) {
        existing.passwordHash = encryptPassword(password);
        dirty = true;
      }
      if (dirty) await existing.save();
      return existing;
    }

    return User.create({
      fullName: env.ADMIN_NAME || 'Evolio Admin',
      email,
      passwordHash: encryptPassword(password),
      role: 'ADMIN',
      timezone: env.DEFAULT_TIMEZONE,
    });
  },
};
