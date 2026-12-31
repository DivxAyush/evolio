import { User } from '../models/User.js';
import { RefreshToken } from '../models/RefreshToken.js';
import { invalidateAuthUserCache } from '../middleware/auth.middleware.js';

export const userRepository = {
  findById(id, select = null) {
    const q = User.findById(id);
    if (select) q.select(select);
    return q.lean().exec();
  },

  findByEmailWithPassword(email) {
    return User.findOne({ email: email.trim().toLowerCase() })
      .select('+passwordHash')
      .lean()
      .exec();
  },

  findByEmail(email) {
    return User.findOne({ email: email.trim().toLowerCase() })
      .select('_id')
      .lean()
      .exec();
  },

  create(data) {
    return User.create(data);
  },

  async updateById(id, update) {
    invalidateAuthUserCache(id);
    return User.findByIdAndUpdate(id, update, { new: true, runValidators: true })
      .lean()
      .exec();
  },

  deleteById(id) {
    invalidateAuthUserCache(id);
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
    const now = new Date();
    const pruneAt = new Date(now.getTime() + 24 * 60 * 60 * 1000);
    return RefreshToken.findOneAndUpdate(
      {
        tokenHash,
        revokedAt: null,
        expiresAt: { $gt: now },
      },
      [
        {
          $set: {
            revokedAt: now,
            expiresAt: { $min: ['$expiresAt', pruneAt] },
          },
        },
      ],
      { new: true }
    ).exec();
  },

  revokeAllForUser(userId) {
    const now = new Date();
    const pruneAt = new Date(now.getTime() + 24 * 60 * 60 * 1000);
    return RefreshToken.updateMany(
      { userId, revokedAt: null },
      { $set: { revokedAt: now, expiresAt: pruneAt } }
    ).exec();
  },

  deleteAllForUser(userId) {
    return RefreshToken.deleteMany({ userId }).exec();
  },
};
