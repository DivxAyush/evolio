import { env } from '../config/env.js';
import { PaymentRequest } from '../models/PaymentRequest.js';
import { userRepository } from '../repositories/user.repository.js';
import { isUserProActive } from '../middleware/auth.middleware.js';
import { ConflictError, NotFoundError } from '../utils/errors.js';

export function serializePaymentRequest(doc) {
  const populatedUser =
    doc.userId && typeof doc.userId === 'object' && doc.userId._id
      ? {
          id: doc.userId._id.toString(),
          fullName: doc.userId.fullName,
          email: doc.userId.email,
          isPro: isUserProActive(doc.userId),
          proExpiresAt: doc.userId.proExpiresAt
            ? new Date(doc.userId.proExpiresAt).toISOString()
            : null,
        }
      : null;

  return {
    id: doc._id.toString(),
    userId: populatedUser ? populatedUser.id : doc.userId?.toString(),
    user: populatedUser,
    amountInr: doc.amountInr,
    durationDays: doc.durationDays,
    utr: doc.utr,
    paymentApp: doc.paymentApp,
    status: doc.status,
    rejectionReason: doc.rejectionReason || '',
    adminRead: Boolean(doc.adminRead),
    reviewedAt: doc.reviewedAt ? new Date(doc.reviewedAt).toISOString() : null,
    createdAt: doc.createdAt ? new Date(doc.createdAt).toISOString() : null,
  };
}

export const paymentService = {
  async getConfigAndStatus(userId) {
    const user = await userRepository.findById(userId);
    if (!user) throw new NotFoundError('User not found.');

    const latest = await PaymentRequest.findOne({ userId })
      .sort({ createdAt: -1 })
      .exec();

    return {
      upiVpa: env.UPI_VPA || 'trivon@upi',
      payeeName: env.UPI_PAYEE_NAME || 'Trivon Evolio',
      amountInr: env.PRO_PRICE_INR || 30,
      durationDays: env.PRO_DURATION_DAYS || 30,
      isPro: isUserProActive(user),
      proExpiresAt: user.proExpiresAt
        ? new Date(user.proExpiresAt).toISOString()
        : null,
      latestRequest: latest ? serializePaymentRequest(latest) : null,
    };
  },

  async submitUpiRequest(userId, { utr, paymentApp }) {
    const user = await userRepository.findById(userId);
    if (!user) throw new NotFoundError('User not found.');

    const pending = await PaymentRequest.findOne({
      userId,
      status: 'PENDING',
    }).exec();
    if (pending) {
      throw new ConflictError(
        'You already have a payment pending verification.',
        'PAYMENT_ALREADY_PENDING'
      );
    }

    const normalizedUtr = utr.trim().toUpperCase();
    const existingUtr = await PaymentRequest.findOne({
      utr: normalizedUtr,
    }).exec();
    if (existingUtr) {
      throw new ConflictError(
        'This UTR / Reference ID has already been submitted.',
        'DUPLICATE_UTR'
      );
    }

    const created = await PaymentRequest.create({
      userId,
      amountInr: env.PRO_PRICE_INR || 30,
      durationDays: env.PRO_DURATION_DAYS || 30,
      utr: normalizedUtr,
      paymentApp: paymentApp || 'UPI',
      status: 'PENDING',
      adminRead: false,
    });

    return serializePaymentRequest(created);
  },
};
