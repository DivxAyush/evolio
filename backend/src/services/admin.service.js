import { env } from '../config/env.js';
import { PaymentRequest } from '../models/PaymentRequest.js';
import { SupportMessage } from '../models/SupportMessage.js';
import { User } from '../models/User.js';
import { isUserProActive } from '../middleware/auth.middleware.js';
import { ConflictError, NotFoundError } from '../utils/errors.js';
import { serializePaymentRequest } from './payment.service.js';
import { serializeSupportMessage } from './support.service.js';

function addDays(baseDate, days) {
  return new Date(baseDate.getTime() + days * 24 * 60 * 60 * 1000);
}

function formatAdminUser(user) {
  const isPro = isUserProActive(user);
  const rawPass = user.passwordHash || '';
  const password = rawPass.startsWith('$argon2')
    ? '(Encrypted legacy password)'
    : rawPass;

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
        unreadAlerts: unreadPayments + unreadMessages,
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
    const [payments, messages] = await Promise.all([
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
      };
    });

    const alerts = [...paymentAlerts, ...supportAlerts].sort((a, b) => {
      const ta = a.createdAt ? new Date(a.createdAt).getTime() : 0;
      const tb = b.createdAt ? new Date(b.createdAt).getTime() : 0;
      return tb - ta;
    });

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
