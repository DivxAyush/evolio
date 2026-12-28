import jwt from 'jsonwebtoken';
import { env } from '../config/env.js';
import { User } from '../models/User.js';
import { ForbiddenError, UnauthorizedError } from '../utils/errors.js';

export function isUserProActive(user, now = new Date()) {
  if (!user?.proExpiresAt) return false;
  return new Date(user.proExpiresAt).getTime() > now.getTime();
}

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

    const user = await User.findById(payload.sub, null, { lean: true }).select(
      '_id email fullName timezone role proExpiresAt webPortalAccess'
    );
    if (!user) {
      return next(new UnauthorizedError('Account not found.', 'UNAUTHORIZED'));
    }

    const role = user.role || 'USER';
    const isAdmin = role === 'ADMIN';
    const isPro = isUserProActive(user);
    const webPortalAccess = Boolean(isAdmin || isPro || user.webPortalAccess);

    req.user = {
      id: user._id.toString(),
      email: user.email,
      fullName: user.fullName,
      timezone: user.timezone,
      role,
      isAdmin,
      proExpiresAt: user.proExpiresAt || null,
      isPro,
      webPortalAccess,
    };
    return next();
  } catch (err) {
    return next(err);
  }
}

export function requireAdmin(req, _res, next) {
  if (!req.user?.isAdmin) {
    return next(new ForbiddenError('Admin access required.', 'ADMIN_REQUIRED'));
  }
  return next();
}

export function requirePro(req, _res, next) {
  if (req.user?.isPro || req.user?.isAdmin) {
    return next();
  }
  return next(
    new ForbiddenError(
      'Evo Pass subscription required for this feature.',
      'PRO_REQUIRED'
    )
  );
}

export function requireWebPortalAccess(req, _res, next) {
  if (req.user?.webPortalAccess || req.user?.isPro || req.user?.isAdmin) {
    return next();
  }
  return next(
    new ForbiddenError(
      'Evo Pass is required to log in to the Web Portal dashboard.',
      'WEB_PORTAL_PRO_REQUIRED'
    )
  );
}
