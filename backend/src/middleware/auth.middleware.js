import jwt from 'jsonwebtoken';
import { env } from '../config/env.js';
import { User } from '../models/User.js';
import { UnauthorizedError } from '../utils/errors.js';

export async function requireAuth(req, _res, next) {
  try {
    const authHeader = req.headers.authorization;
    if (!authHeader || !authHeader.startsWith('Bearer ')) {
      return next(new UnauthorizedError('Authentication required.', 'UNAUTHORIZED'));
    }

    const token = authHeader.slice(7).trim();
    if (!token) {
      return next(new UnauthorizedError('Authentication required.', 'UNAUTHORIZED'));
    }

    let payload;
    try {
      payload = jwt.verify(token, env.JWT_ACCESS_SECRET);
    } catch (err) {
      if (err.name === 'TokenExpiredError') {
        return next(new UnauthorizedError('Session expired.', 'TOKEN_EXPIRED'));
      }
      return next(new UnauthorizedError('Invalid access token.', 'INVALID_TOKEN'));
    }

    if (!payload?.sub || payload.type !== 'access') {
      return next(new UnauthorizedError('Invalid access token.', 'INVALID_TOKEN'));
    }

    const user = await User.findById(payload.sub).select('_id email fullName timezone');
    if (!user) {
      return next(new UnauthorizedError('Account not found.', 'UNAUTHORIZED'));
    }

    req.user = {
      id: user._id.toString(),
      email: user.email,
      fullName: user.fullName,
      timezone: user.timezone,
    };
    return next();
  } catch (err) {
    return next(err);
  }
}
