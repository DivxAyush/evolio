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
      approvedPayments,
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
      PaymentRequest.find({ status: 'APPROVED' }).select('amountInr').lean(),
      SupportMessage.countDocuments({ status: 'OPEN' }),
      PaymentRequest.countDocuments({ adminRead: false }),
      SupportMessage.countDocuments({ adminRead: false }),
      User.countDocuments({ ...userFilter, adminSignupRead: false }),
      PaymentRequest.find({ status: 'PENDING' })
        .sort({ createdAt: -1 })
        .limit(5)
        .populate('userId', 'fullName email proExpiresAt')
        .exec(),
      SupportMessage.find({ status: 'OPEN' })
        .sort({ createdAt: -1 })
        .limit(5)
        .populate('userId', 'fullName email')
        .exec(),
    ]);

    const totalApprovedRevenueInr = approvedPayments.reduce(
      (sum, item) => sum + (Number(item.amountInr) || 0),
      0
    );

    return {
      stats: {
        totalUsers,
        proUsers,
        freeUsers: Math.max(0, totalUsers - proUsers),
        pendingPayments,
        approvedPaymentsCount: approvedPayments.length,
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
      .select('+passwordHash')
      .sort({ createdAt: -1 })
      .limit(200)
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
    } else {
      user.proExpiresAt = null;
    }

    await user.save();
    return formatAdminUser(user);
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
        .exec(),
      SupportMessage.find({ userId: user._id })
        .sort({ createdAt: -1 })
        .limit(20)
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
      .exec();
    return list.map(serializePaymentRequest);
  },

  async reviewPayment(paymentId, adminId, { action, rejectionReason = '' }) {
    const reqDoc = await PaymentRequest.findById(paymentId).exec();
    if (!reqDoc) throw new NotFoundError('Payment request not found.');

    if (reqDoc.status !== 'PENDING') {
      throw new ConflictError(
        `Payment request has already been ${reqDoc.status.toLowerCase()}.`,
        'ALREADY_REVIEWED'
      );
    }

    const now = new Date();
    reqDoc.reviewedBy = adminId;
    reqDoc.reviewedAt = now;
    reqDoc.adminRead = true;

    if (action === 'APPROVE') {
      reqDoc.status = 'APPROVED';
      reqDoc.rejectionReason = '';
      await reqDoc.save();

      const user = await User.findById(reqDoc.userId).exec();
      if (user) {
        const base =
          user.proExpiresAt && new Date(user.proExpiresAt) > now
            ? new Date(user.proExpiresAt)
            : now;
        user.proExpiresAt = addDays(base, reqDoc.durationDays || 30);
        await user.save();
      }
    } else {
      reqDoc.status = 'REJECTED';
      reqDoc.rejectionReason =
        rejectionReason.trim() || 'UTR could not be verified.';
      await reqDoc.save();
    }

    const populated = await PaymentRequest.findById(paymentId)
      .populate('userId', 'fullName email proExpiresAt')
      .exec();
    return serializePaymentRequest(populated);
  },

  async getNotificationsFeed() {
    const [payments, messages, newUsers] = await Promise.all([
      PaymentRequest.find({})
        .sort({ createdAt: -1 })
        .limit(60)
        .populate('userId', 'fullName email proExpiresAt')
        .exec(),
      SupportMessage.find({})
        .sort({ createdAt: -1 })
        .limit(60)
        .populate('userId', 'fullName email')
        .exec(),
      User.find({ role: { $ne: 'ADMIN' } })
        .select('+passwordHash')
        .sort({ createdAt: -1 })
        .limit(40)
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
    const doc = await SupportMessage.findById(messageId).exec();
    if (!doc) throw new NotFoundError('Support message not found.');

    doc.adminReply = adminReply.trim();
    doc.status = status;
    doc.repliedBy = adminId;
    doc.adminRead = true;
    if (status === 'RESOLVED') {
      doc.resolvedAt = new Date();
    }
    await doc.save();

    const populated = await SupportMessage.findById(messageId)
      .populate('userId', 'fullName email')
      .exec();
    return serializeSupportMessage(populated);
  },
};
