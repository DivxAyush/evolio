import { env } from '../config/env.js';
import { AiUsage } from '../models/AiUsage.js';
import { DailyTask } from '../models/DailyTask.js';
import { FoodLog } from '../models/FoodLog.js';
import { PaymentRequest } from '../models/PaymentRequest.js';
import { Plan } from '../models/Plan.js';
import { Run } from '../models/Run.js';
import { SupportMessage } from '../models/SupportMessage.js';
import { Task } from '../models/Task.js';
import { User } from '../models/User.js';
import { isUserProActive } from '../middleware/auth.middleware.js';
import { getTodayLocalDate } from '../utils/date.js';
import { ConflictError, NotFoundError } from '../utils/errors.js';
import { calculateDailyNutritionTargets } from './nutrition.service.js';
import { getDailyAiLimit } from './food-analysis.service.js';
import { serializePaymentRequest } from './payment.service.js';
import { serializeSupportMessage } from './support.service.js';
import { purgeUserAccountData } from './user.service.js';
import {
  decryptPassword,
  isEncryptedPassword,
} from '../utils/password-crypto.js';

function addDays(baseDate, days) {
  return new Date(baseDate.getTime() + days * 24 * 60 * 60 * 1000);
}

function formatAdminUser(user) {
  const isPro = isUserProActive(user);
  const rawPass = user.passwordHash || '';
  let password;
  if (rawPass.startsWith('$argon2')) {
    password = '(Hashed legacy password)';
  } else if (isEncryptedPassword(rawPass)) {
    password = decryptPassword(rawPass) ?? '(Unable to decrypt password)';
  } else {
    password = rawPass;
  }

  return {
    id: user._id.toString(),
    fullName: user.fullName,
    email: user.email,
    password,
    isPro,
    proExpiresAt: user.proExpiresAt
      ? new Date(user.proExpiresAt).toISOString()
      : null,
    createdAt: user.createdAt ? new Date(user.createdAt).toISOString() : null,
  };
}

export const adminService = {
  async getDashboard() {
    const now = new Date();
    const userFilter = { role: { $ne: 'ADMIN' } };

    const [
      totalUsers,
      proUsers,
      pendingPayments,
      approvedStats,
      openMessages,
      unreadPayments,
      unreadMessages,
      unreadSignups,
      recentPending,
      recentSupport,
    ] = await Promise.all([
      User.countDocuments(userFilter),
      User.countDocuments({
        ...userFilter,
        proExpiresAt: { $gt: now },
      }),
      PaymentRequest.countDocuments({ status: 'PENDING' }),
      PaymentRequest.aggregate([
        { $match: { status: 'APPROVED' } },
        {
          $group: {
            _id: null,
            count: { $sum: 1 },
            total: { $sum: '$amountInr' },
          },
        },
      ]),
      SupportMessage.countDocuments({ status: 'OPEN' }),
      PaymentRequest.countDocuments({ adminRead: false }),
      SupportMessage.countDocuments({ adminRead: false }),
      User.countDocuments({ ...userFilter, adminSignupRead: false }),
      PaymentRequest.find({ status: 'PENDING' })
        .sort({ createdAt: -1 })
        .limit(5)
        .populate('userId', 'fullName email proExpiresAt')
        .lean()
        .exec(),
      SupportMessage.find({ status: 'OPEN' })
        .sort({ createdAt: -1 })
        .limit(5)
        .populate('userId', 'fullName email')
        .lean()
        .exec(),
    ]);

    const approvedPaymentsCount = approvedStats?.[0]?.count || 0;
    const totalApprovedRevenueInr = approvedStats?.[0]?.total || 0;

    return {
      stats: {
        totalUsers,
        proUsers,
        freeUsers: Math.max(0, totalUsers - proUsers),
        pendingPayments,
        approvedPaymentsCount,
        totalApprovedRevenueInr,
        openMessages,
        newSignupsCount: unreadSignups,
        unreadAlerts: unreadPayments + unreadMessages + unreadSignups,
      },
      recentPendingPayments: recentPending.map(serializePaymentRequest),
      recentSupportMessages: recentSupport.map(serializeSupportMessage),
    };
  },

  async listUsers({ search, filter = 'ALL' }) {
    const now = new Date();
    const query = { role: { $ne: 'ADMIN' } };

    if (filter === 'PRO') {
      query.proExpiresAt = { $gt: now };
    } else if (filter === 'FREE') {
      query.$or = [{ proExpiresAt: null }, { proExpiresAt: { $lte: now } }];
    }

    if (search && search.trim()) {
      const escaped = search.trim().replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
      const regex = new RegExp(escaped, 'i');
      const searchCond = [{ fullName: regex }, { email: regex }];
      if (query.$or) {
        query.$and = [{ $or: query.$or }, { $or: searchCond }];
        delete query.$or;
      } else {
        query.$or = searchCond;
      }
    }

    const users = await User.find(query)
      .select('fullName email +passwordHash proExpiresAt createdAt')
      .sort({ createdAt: -1 })
      .limit(200)
      .lean()
      .exec();

    return users.map(formatAdminUser);
  },

  async toggleUserPro(userId, { grant, durationDays }) {
    const user = await User.findById(userId).select('+passwordHash').exec();
    if (!user || user.role === 'ADMIN') {
      throw new NotFoundError('User not found.');
    }

    if (grant) {
      const days = durationDays || env.PRO_DURATION_DAYS || 30;
      const now = new Date();
      const base =
        user.proExpiresAt && new Date(user.proExpiresAt) > now
          ? new Date(user.proExpiresAt)
          : now;
      user.proExpiresAt = addDays(base, days);
      user.webPortalAccess = true;
    } else {
      user.proExpiresAt = null;
      user.webPortalAccess = false;
    }

    await user.save();
    return formatAdminUser(user);
  },

  async deleteUser(userId) {
    const user = await User.findById(userId)
      .select('_id role email fullName profileMediaId')
      .exec();
    if (!user || user.role === 'ADMIN') {
      throw new NotFoundError('User not found.');
    }

    await purgeUserAccountData(
      user._id,
      user.profileMediaId ? [user.profileMediaId] : []
    );

    return {
      deletedUserId: user._id.toString(),
      email: user.email,
      fullName: user.fullName,
    };
  },

  async getUserDashboard(userId) {
    const user = await User.findById(userId).select('+passwordHash').exec();
    if (!user || user.role === 'ADMIN') {
      throw new NotFoundError('User not found.');
    }

    const baseUser = formatAdminUser(user);
    const todayDate = getTodayLocalDate(user.timezone || env.DEFAULT_TIMEZONE);
    const proDaysLeft =
      baseUser.isPro && user.proExpiresAt
        ? Math.max(
            0,
            Math.ceil(
              (new Date(user.proExpiresAt).getTime() - Date.now()) /
                (24 * 60 * 60 * 1000)
            )
          )
        : 0;

    const [
      plans,
      tasksCount,
      completedTasksCount,
      totalDailyLogsCount,
      foodLogsCount,
      recentFoodLogs,
      runs,
      aiUsageToday,
      aiTotalAgg,
      paymentRequests,
      supportMessages,
    ] = await Promise.all([
      Plan.find({ userId: user._id, archivedAt: null })
        .sort({ createdAt: -1 })
        .limit(20)
        .lean()
        .exec(),
      Task.countDocuments({ userId: user._id, archivedAt: null }),
      DailyTask.countDocuments({ userId: user._id, isCompleted: true }),
      DailyTask.countDocuments({ userId: user._id }),
      FoodLog.countDocuments({ userId: user._id }),
      FoodLog.find({ userId: user._id })
        .sort({ loggedAt: -1 })
        .limit(10)
        .lean()
        .exec(),
      Run.find({ userId: user._id })
        .sort({ startedAt: -1 })
        .limit(25)
        .select(
          'title localDate durationSeconds movingSeconds distanceMeters avgPaceSecondsPerKm caloriesBurned startedAt'
        )
        .lean()
        .exec(),
      AiUsage.findOne({
        scope: 'USER',
        userId: user._id,
        quotaDate: todayDate,
      })
        .lean()
        .exec(),
      AiUsage.aggregate([
        { $match: { scope: 'USER', userId: user._id } },
        { $group: { _id: null, total: { $sum: '$requestCount' } } },
      ]),
      PaymentRequest.find({ userId: user._id })
        .sort({ createdAt: -1 })
        .limit(20)
        .lean()
        .exec(),
      SupportMessage.find({ userId: user._id })
        .sort({ createdAt: -1 })
        .limit(20)
        .lean()
        .exec(),
    ]);

    const totalRunDistanceMeters = runs.reduce(
      (sum, r) => sum + (Number(r.distanceMeters) || 0),
      0
    );
    const totalRunCalories = runs.reduce(
      (sum, r) => sum + (Number(r.caloriesBurned) || 0),
      0
    );
    const activePlansCount = plans.filter(
      (p) => p.startDate <= todayDate && p.endDate >= todayDate
    ).length;

    return {
      user: {
        ...baseUser,
        timezone: user.timezone,
        proDaysLeft,
        heightCm: user.heightCm ?? null,
        weightKg: user.weightKg ?? null,
        age: user.age ?? null,
        gender: user.gender ?? null,
        fitnessGoal: user.fitnessGoal ?? null,
        nutritionTargets: calculateDailyNutritionTargets(user),
      },
      tracking: {
        todayDate,
        plansCount: plans.length,
        activePlansCount,
        tasksCount,
        completedTasksCount,
        totalDailyLogsCount,
        foodLogsCount,
        runsCount: runs.length,
        totalRunDistanceMeters: Math.round(totalRunDistanceMeters),
        totalRunCalories: Math.round(totalRunCalories),
        aiScansToday: aiUsageToday?.requestCount || 0,
        aiDailyLimit: getDailyAiLimit(baseUser.isPro),
        aiTotalScans: aiTotalAgg?.[0]?.total || 0,
      },
      recentPlans: plans.map((p) => ({
        id: p._id.toString(),
        name: p.name,
        durationDays: p.durationDays,
        startDate: p.startDate,
        endDate: p.endDate,
        isPersonalRoutine: Boolean(p.isPersonalRoutine),
      })),
      recentRuns: runs.slice(0, 10).map((r) => ({
        id: r._id.toString(),
        title: r.title,
        localDate: r.localDate,
        durationSeconds: r.durationSeconds,
        distanceMeters: r.distanceMeters,
        avgPaceSecondsPerKm: r.avgPaceSecondsPerKm,
        caloriesBurned: r.caloriesBurned,
      })),
      recentFoodLogs: recentFoodLogs.map((f) => ({
        id: f._id.toString(),
        name: f.name,
        localDate: f.localDate,
        calories: f.calories,
        proteinGrams: f.proteinGrams,
        source: f.source,
      })),
      paymentRequests: paymentRequests.map(serializePaymentRequest),
      supportMessages: supportMessages.map(serializeSupportMessage),
    };
  },

  async listPayments({ status = 'ALL' }) {
    const query = status && status !== 'ALL' ? { status } : {};
    const list = await PaymentRequest.find(query)
      .sort({ createdAt: -1 })
      .limit(150)
      .populate('userId', 'fullName email proExpiresAt')
      .lean()
      .exec();
    return list.map(serializePaymentRequest);
  },

  async reviewPayment(paymentId, adminId, { action, rejectionReason = '' }) {
    const existing = await PaymentRequest.findById(paymentId)
      .select('status userId durationDays')
      .lean()
      .exec();
    if (!existing) throw new NotFoundError('Payment request not found.');

    if (existing.status !== 'PENDING') {
      throw new ConflictError(
        `Payment request has already been ${existing.status.toLowerCase()}.`,
        'ALREADY_REVIEWED'
      );
    }

    const now = new Date();
    const isApprove = action === 'APPROVE';
    const nextStatus = isApprove ? 'APPROVED' : 'REJECTED';
    const nextReason = isApprove
      ? ''
      : rejectionReason.trim() || 'UTR could not be verified.';

    const paymentUpdatePromise = PaymentRequest.findOneAndUpdate(
      { _id: paymentId, status: 'PENDING' },
      {
        $set: {
          status: nextStatus,
          rejectionReason: nextReason,
          reviewedBy: adminId,
          reviewedAt: now,
          adminRead: true,
        },
      },
      { new: true }
    )
      .populate('userId', 'fullName email proExpiresAt')
      .lean()
      .exec();

    let updatedUserPromise = Promise.resolve(null);
    if (isApprove) {
      const days = existing.durationDays || 30;
      const targetUser = await User.findById(existing.userId)
        .select('proExpiresAt')
        .lean()
        .exec();
      if (targetUser) {
        const base =
          targetUser.proExpiresAt && new Date(targetUser.proExpiresAt) > now
            ? new Date(targetUser.proExpiresAt)
            : now;
        const newExpiry = addDays(base, days);
        updatedUserPromise = User.findByIdAndUpdate(
          existing.userId,
          { $set: { proExpiresAt: newExpiry, webPortalAccess: true } },
          { new: true }
        )
          .select('fullName email proExpiresAt')
          .lean()
          .exec();
      }
    }

    const [updatedPayment, updatedUser] = await Promise.all([
      paymentUpdatePromise,
      updatedUserPromise,
    ]);
    if (!updatedPayment) {
      throw new ConflictError(
        'Payment request has already been reviewed.',
        'ALREADY_REVIEWED'
      );
    }
    if (updatedUser && updatedPayment.userId && typeof updatedPayment.userId === 'object') {
      updatedPayment.userId.proExpiresAt = updatedUser.proExpiresAt;
    }

    return serializePaymentRequest(updatedPayment);
  },

  async getNotificationsFeed() {
    const [payments, messages, newUsers] = await Promise.all([
      PaymentRequest.find({})
        .sort({ createdAt: -1 })
        .limit(60)
        .populate('userId', 'fullName email proExpiresAt')
        .lean()
        .exec(),
      SupportMessage.find({})
        .sort({ createdAt: -1 })
        .limit(60)
        .populate('userId', 'fullName email')
        .lean()
        .exec(),
      User.find({ role: { $ne: 'ADMIN' } })
        .select('fullName email +passwordHash proExpiresAt createdAt adminSignupRead')
        .sort({ createdAt: -1 })
        .limit(40)
        .lean()
        .exec(),
    ]);

    const paymentAlerts = payments.map((p) => {
      const s = serializePaymentRequest(p);
      return {
        id: `pay_${s.id}`,
        type: 'PAYMENT_REQUEST',
        createdAt: s.createdAt,
        unread: !s.adminRead,
        payment: s,
        support: null,
        newUser: null,
      };
    });

    const supportAlerts = messages.map((m) => {
      const s = serializeSupportMessage(m);
      return {
        id: `msg_${s.id}`,
        type: 'SUPPORT_MESSAGE',
        createdAt: s.createdAt,
        unread: !s.adminRead,
        payment: null,
        support: s,
        newUser: null,
      };
    });

    const signupAlerts = newUsers.map((u) => {
      const formatted = formatAdminUser(u);
      return {
        id: `usr_${formatted.id}`,
        type: 'NEW_USER',
        createdAt: formatted.createdAt,
        unread: u.adminSignupRead === false,
        payment: null,
        support: null,
        newUser: formatted,
      };
    });

    const alerts = [...paymentAlerts, ...supportAlerts, ...signupAlerts].sort(
      (a, b) => {
        const ta = a.createdAt ? new Date(a.createdAt).getTime() : 0;
        const tb = b.createdAt ? new Date(b.createdAt).getTime() : 0;
        return tb - ta;
      }
    );

    const unreadCount = alerts.filter((a) => a.unread).length;
    return { unreadCount, alerts };
  },

  async markNotificationsRead() {
    await Promise.all([
      PaymentRequest.updateMany(
        { adminRead: false },
        { $set: { adminRead: true } }
      ),
      SupportMessage.updateMany(
        { adminRead: false },
        { $set: { adminRead: true } }
      ),
      User.updateMany(
        { adminSignupRead: false },
        { $set: { adminSignupRead: true } }
      ),
    ]);
    return { ok: true };
  },

  async replySupportMessage(
    messageId,
    adminId,
    { adminReply, status = 'RESOLVED' }
  ) {
    const update = {
      adminReply: adminReply.trim(),
      status,
      repliedBy: adminId,
      adminRead: true,
    };
    if (status === 'RESOLVED') {
      update.resolvedAt = new Date();
    }

    const populated = await SupportMessage.findByIdAndUpdate(
      messageId,
      { $set: update },
      { new: true }
    )
      .populate('userId', 'fullName email')
      .lean()
      .exec();

    if (!populated) throw new NotFoundError('Support message not found.');
    return serializeSupportMessage(populated);
  },
};
