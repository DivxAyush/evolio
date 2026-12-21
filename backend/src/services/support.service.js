import { SupportMessage } from '../models/SupportMessage.js';
import { userRepository } from '../repositories/user.repository.js';
import { NotFoundError } from '../utils/errors.js';

export function serializeSupportMessage(doc) {
  const populatedUser =
    doc.userId && typeof doc.userId === 'object' && doc.userId._id
      ? {
          id: doc.userId._id.toString(),
          fullName: doc.userId.fullName,
          email: doc.userId.email,
        }
      : null;

  return {
    id: doc._id.toString(),
    userId: populatedUser ? populatedUser.id : doc.userId?.toString(),
    user: populatedUser,
    subject: doc.subject,
    message: doc.message,
    status: doc.status,
    adminReply: doc.adminReply || '',
    adminRead: Boolean(doc.adminRead),
    resolvedAt: doc.resolvedAt ? new Date(doc.resolvedAt).toISOString() : null,
    createdAt: doc.createdAt ? new Date(doc.createdAt).toISOString() : null,
  };
}

export const supportService = {
  async createMessage(userId, { subject, message }) {
    const user = await userRepository.findById(userId);
    if (!user) throw new NotFoundError('User not found.');

    const created = await SupportMessage.create({
      userId,
      subject: subject.trim(),
      message: message.trim(),
      status: 'OPEN',
      adminRead: false,
    });

    return serializeSupportMessage(created);
  },

  async listUserMessages(userId) {
    const list = await SupportMessage.find({ userId })
      .sort({ createdAt: -1 })
      .limit(50)
      .exec();
    return list.map(serializeSupportMessage);
  },
};
