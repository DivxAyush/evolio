import { createApp } from './app.js';
import { connectDatabase, disconnectDatabase } from './config/database.js';
import { assertStartupEnv, env } from './config/env.js';
import { authService } from './services/auth.service.js';
import { logger } from './utils/logger.js';

async function start() {
  assertStartupEnv(env);
  await connectDatabase(env.MONGODB_URI);
  await authService.ensureAdminUser();

  const app = createApp();
  const server = app.listen(env.PORT, env.HOST, () => {
    logger.info('Evolio backend server started', {
      host: env.HOST,
      port: env.PORT,
      environment: env.NODE_ENV,
    });
  });

  const shutdown = async (signal) => {
    logger.info(`Received ${signal}, shutting down gracefully`);
    server.close(async () => {
      await disconnectDatabase();
      process.exit(0);
    });
  };

  process.on('SIGINT', () => shutdown('SIGINT'));
  process.on('SIGTERM', () => shutdown('SIGTERM'));
}

start().catch((err) => {
  logger.error('Failed to start Evolio backend server', {
    errorMessage: err?.message,
  });
  process.exit(1);
});
