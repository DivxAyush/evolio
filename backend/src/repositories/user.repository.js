import { User } from '../models/User.js';
import { RefreshToken } from '../models/RefreshToken.js';

export const userRepository = {
  findById(id, select = null) {
    const q = User.findById(id);
    if (select) q.select(select);
    return q.exec();
  },

  findByEmailWithPassword(email) {
    return User.findOne({ email: email.trim().toLowerCase() })
      .select('+passwordHash')
      .exec();
  },

  findByEmail(email) {
    return User.findOne({ email: email.trim().toLowerCase() }).exec();
  },

  create(data) {
    return User.create(data);
  },

  updateById(id, update) {
    return User.findByIdAndUpdate(id, update, { new: true, runValidators: true }).exec();
  },

  deleteById(id) {
    return User.findByIdAndDelete(id).exec();
  },
};

export const refreshTokenRepository = {
  create(data) {
    return RefreshToken.create(data);
  },

  findByHash(tokenHash) {
    return RefreshToken.findOne({ tokenHash }).exec();
  },

  revokeAtomically(tokenHash) {
    return RefreshToken.findOneAndUpdate(
      {
        tokenHash,
        revokedAt: null,
        expiresAt: { $gt: new Date() },
      },
      { $set: { revokedAt: new Date() } },
      { new: true }
    ).exec();
  },

  revokeAllForUser(userId) {
    return RefreshToken.updateMany(
      { userId, revokedAt: null },
      { $set: { revokedAt: new Date() } }
    ).exec();
  },

  deleteAllForUser(userId) {
    return RefreshToken.deleteMany({ userId }).exec();
  },
};
