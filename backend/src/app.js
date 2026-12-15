import cors from 'cors';
import express from 'express';
import helmet from 'helmet';
import mongoose from 'mongoose';
import { env } from './config/env.js';
import { errorHandler, notFoundHandler } from './middleware/error.middleware.js';
import { apiRateLimiter } from './middleware/rate-limit.middleware.js';
import v1Routes from './routes/index.js';

export function createApp() {
  const app = express();

  app.disable('x-powered-by');
  app.set('trust proxy', 1);

  app.use(
    helmet({
      crossOriginResourcePolicy: { policy: 'cross-origin' },
    })
  );

  const allowedOrigins = env.CORS_ORIGIN
    ? env.CORS_ORIGIN.split(',').map((o) => o.trim()).filter(Boolean)
    : null;

  app.use(
    cors({
      origin: allowedOrigins && allowedOrigins.length > 0 ? allowedOrigins : true,
      credentials: false,
      methods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'],
      allowedHeaders: ['Content-Type', 'Authorization'],
    })
  );

  app.use(express.json({ limit: '100kb' }));
  app.use(express.urlencoded({ extended: false, limit: '100kb' }));

  const keepAliveHandler = (_req, res) => {
    const dbReady = mongoose.connection.readyState === 1;
    res.set('Cache-Control', 'no-store');
    return res.status(200).json({
      success: true,
      status: 'ok',
      service: 'evolio-backend',
      database: dbReady ? 'connected' : 'disconnected',
      uptimeSeconds: Math.floor(process.uptime()),
      timestamp: new Date().toISOString(),
    });
  };

  app.get('/', (_req, res) => {
    return res.status(200).json({
      success: true,
      message: 'Evolio API is running.',
      health: '/api/v1/health',
      keepAlive: '/healthz',
    });
  });

  // Lightweight unthrottled endpoints for cronjob / uptime keep-alive pings
  app.get('/healthz', keepAliveHandler);
  app.get('/api/v1/healthz', keepAliveHandler);
  app.get('/api/v1/keep-alive', keepAliveHandler);

  app.use('/api/v1', apiRateLimiter, v1Routes);

  app.use(notFoundHandler);
  app.use(errorHandler);

  return app;
}
