import { createApp } from '../src/app.js';
import { connectDatabase } from '../src/config/database.js';
import { assertStartupEnv, env } from '../src/config/env.js';
import { authService } from '../src/services/auth.service.js';
import { logger } from '../src/utils/logger.js';

const app = createApp();
let readyPromise = null;

async function ensureServerlessReady() {
  if (!readyPromise) {
    readyPromise = (async () => {
      assertStartupEnv(env);
      await connectDatabase(env.MONGODB_URI);
      void authService.ensureAdminUser().catch((err) => {
        logger.warn('Background admin seed check failed', {
          errorMessage: err?.message,
        });
      });
    })().catch((err) => {
      readyPromise = null;
      throw err;
    });
  }
  return readyPromise;
}

export default async function handler(req, res) {
  try {
    await ensureServerlessReady();
  } catch (err) {
    logger.error('Vercel serverless startup failed', {
      errorMessage: err?.message,
    });
    return res.status(500).json({
      success: false,
      code: 'SERVER_STARTUP_ERROR',
      message: err?.message || 'Server failed to initialize.',
    });
  }

  return app(req, res);
}
