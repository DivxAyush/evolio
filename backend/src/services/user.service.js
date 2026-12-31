import mongoose from 'mongoose';
import { Achievement } from '../models/Achievement.js';
import { AdminEvent } from '../models/AdminEvent.js';
import { AiUsage } from '../models/AiUsage.js';
import { DailyStepLog } from '../models/DailyStepLog.js';
import { DailyTask } from '../models/DailyTask.js';
import { EvoGroup } from '../models/EvoGroup.js';
import { EvoGroupInvite } from '../models/EvoGroupInvite.js';
import { FoodLog } from '../models/FoodLog.js';
import { PaymentRequest } from '../models/PaymentRequest.js';
import { Run } from '../models/Run.js';
import { SupportMessage } from '../models/SupportMessage.js';
import { Task } from '../models/Task.js';
import { TaskVersion } from '../models/TaskVersion.js';
import { planRepository } from '../repositories/plan.repository.js';
import { refreshTokenRepository, userRepository } from '../repositories/user.repository.js';
import { NotFoundError, UnauthorizedError } from '../utils/errors.js';
import { serializeUser, ensureUserCode, verifyUserPassword } from './auth.service.js';
import { encryptPassword } from '../utils/password-crypto.js';
import { mediaService } from './media.service.js';

export async function purgeUserAccountData(
  userId,
  extraMediaIds = [],
  auditMeta = null
) {
  await mediaService.deleteAllUserMedia(userId, extraMediaIds);
  await Promise.all([
    Achievement.deleteMany({ userId }),
    AiUsage.deleteMany({ scope: 'USER', userId }),
    DailyTask.deleteMany({ userId }),
    DailyStepLog.deleteMany({ userId }),
    EvoGroupInvite.deleteMany({
      $or: [{ inviteeId: userId }, { inviterId: userId }],
    }),
    EvoGroup.deleteMany({ ownerId: userId }),
    EvoGroup.updateMany({ memberIds: userId }, { $pull: { memberIds: userId } }),
    FoodLog.deleteMany({ userId }),
    PaymentRequest.deleteMany({ userId }),
    Run.deleteMany({ userId }),
    SupportMessage.deleteMany({ userId }),
    TaskVersion.deleteMany({ userId }),
    Task.deleteMany({ userId }),
    planRepository.deleteAllForUser(userId),
    refreshTokenRepository.deleteAllForUser(userId),
  ]);
  await userRepository.deleteById(userId);
  if (auditMeta && mongoose.connection.readyState === 1) {
    try {
      await AdminEvent.create({
        type: 'USER_DELETED',
        targetUserId: userId.toString(),
        fullName: auditMeta.fullName || 'Deleted User',
        email: auditMeta.email || '',
        actor: auditMeta.actor === 'ADMIN' ? 'ADMIN' : 'SELF',
        adminRead: false,
      });
    } catch (_) {}
  }
}

export const userService = {
  async getProfile(userId) {
    const user = await userRepository.findById(userId);
    if (!user) throw new NotFoundError('User not found.');
    const hydrated = await ensureUserCode(user);
    return serializeUser(hydrated);
  },

  async updateProfile(
    userId,
    {
      fullName,
      timezone,
      profileMediaId,
      heightCm,
      weightKg,
      age,
      gender,
      fitnessGoal,
      customCalorieTarget,
      customProteinTarget,
    }
  ) {
    const existing = await userRepository.findById(userId);
    if (!existing) throw new NotFoundError('User not found.');

    const update = {};
    if (fullName !== undefined) update.fullName = fullName.trim();
    if (timezone !== undefined) update.timezone = timezone;
    if (heightCm !== undefined) update.heightCm = heightCm;
    if (weightKg !== undefined) update.weightKg = weightKg;
    if (age !== undefined) update.age = age;
    if (gender !== undefined) update.gender = gender;
    if (fitnessGoal !== undefined) update.fitnessGoal = fitnessGoal;
    if (customCalorieTarget !== undefined) {
      update.customCalorieTarget = customCalorieTarget;
    }
    if (customProteinTarget !== undefined) {
      update.customProteinTarget = customProteinTarget;
    }

    let previousMediaId = null;
    if (profileMediaId !== undefined) {
      if (profileMediaId !== null) {
        await mediaService.assertMediaOwnership(profileMediaId, userId);
      }
      if (
        existing.profileMediaId &&
        existing.profileMediaId.toString() !== profileMediaId
      ) {
        previousMediaId = existing.profileMediaId;
      }
      update.profileMediaId = profileMediaId;
    }

    const updated = await userRepository.updateById(userId, { $set: update });

    if (previousMediaId) {
      await mediaService.deleteMediaIfUnreferenced(previousMediaId, userId);
    }

    return serializeUser(updated);
  },

  async updatePreferences(userId, prefs) {
    const updated = await userRepository.updateById(userId, { $set: prefs });
    if (!updated) throw new NotFoundError('User not found.');
    return serializeUser(updated);
  },

  async getNotificationPreferences(userId) {
    const user = await userRepository.findById(userId);
    if (!user) throw new NotFoundError('User not found.');
    return {
      notificationsEnabled: user.notificationsEnabled,
      taskRemindersEnabled: user.taskRemindersEnabled,
      dailyReminderEnabled: user.dailyReminderEnabled,
      dailyReminderTime: user.dailyReminderTime,
      notificationPrivacy: user.notificationPrivacy,
      soundEnabled: user.soundEnabled,
      vibrationEnabled: user.vibrationEnabled,
    };
  },

  async changePassword(userId, { newPassword }) {
    const user = await userRepository.findById(userId);
    if (!user) throw new NotFoundError('User not found.');

    await userRepository.updateById(userId, {
      $set: { passwordHash: encryptPassword(newPassword) },
    });
    await refreshTokenRepository.revokeAllForUser(userId);
  },

  async deleteAccount(userId, { password }) {
    const user = await userRepository.findById(userId, '+passwordHash');
    if (!user) throw new NotFoundError('User not found.');

    const valid = await verifyUserPassword(user.passwordHash, password);
    if (!valid) {
      throw new UnauthorizedError('Password confirmation failed.', 'INVALID_PASSWORD');
    }

    await purgeUserAccountData(
      userId,
      user.profileMediaId ? [user.profileMediaId] : [],
      {
        fullName: user.fullName,
        email: user.email,
        actor: 'SELF',
      }
    );
  },
};
