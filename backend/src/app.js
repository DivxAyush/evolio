import cors from 'cors';
import express from 'express';
import helmet from 'helmet';
import mongoose from 'mongoose';
import { env } from './config/env.js';
import { errorHandler, notFoundHandler } from './middleware/error.middleware.js';
import { apiRateLimiter } from './middleware/rate-limit.middleware.js';
import { requestTelemetryMiddleware } from './utils/telemetry.js';
import v1Routes from './routes/index.js';

function renderBrowserStatusHtml({ dbReady, uptimeSeconds }) {
  const dbBadge = dbReady ? 'Connected' : 'Reconnecting';
  return `<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width,initial-scale=1" />
  <title>Evolio API — Service Status</title>
  <style>
    :root { color-scheme: dark; }
    body {
      margin: 0; font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif;
      background: radial-gradient(circle at top, #18230d 0%, #090b08 60%);
      color: #f3f6ef; min-height: 100vh; display: grid; place-items: center; padding: 24px;
    }
    .card {
      width: 100%; max-width: 460px; background: rgba(20, 24, 18, 0.9);
      border: 1px solid rgba(179, 227, 98, 0.25); border-radius: 20px; padding: 28px;
      box-shadow: 0 20px 50px rgba(0, 0, 0, 0.45);
    }
    .pill {
      display: inline-flex; align-items: center; gap: 8px; padding: 6px 12px;
      border-radius: 999px; background: rgba(179, 227, 98, 0.14); color: #b3e362;
      font-size: 12px; font-weight: 700; letter-spacing: 0.04em; text-transform: uppercase;
    }
    .dot { width: 8px; height: 8px; border-radius: 50%; background: #b3e362; }
    h1 { margin: 16px 0 6px; font-size: 24px; letter-spacing: -0.02em; }
    p { margin: 0 0 20px; color: #a8b0a0; font-size: 14px; line-height: 1.5; }
    .meta {
      display: grid; gap: 10px; padding: 14px; border-radius: 12px;
      background: rgba(255, 255, 255, 0.03); border: 1px solid rgba(255, 255, 255, 0.07);
      font-size: 13px;
    }
    .row { display: flex; justify-content: space-between; gap: 12px; }
    .label { color: #8c9684; }
    .val { font-weight: 600; color: #eef3e8; }
    a { color: #b3e362; text-decoration: none; }
  </style>
  <script defer src="/_vercel/insights/script.js"></script>
  <script defer src="/_vercel/speed-insights/script.js"></script>
</head>
<body>
  <main class="card">
    <span class="pill"><span class="dot"></span>Operational</span>
    <h1>Evolio by Trivon</h1>
    <p>Production REST API for daily routines, AI nutrition scans, Smart Athletics tracking, and Evolio Pro.</p>
    <div class="meta">
      <div class="row"><span class="label">Database</span><span class="val">${dbBadge}</span></div>
      <div class="row"><span class="label">Uptime</span><span class="val">${uptimeSeconds}s</span></div>
      <div class="row"><span class="label">Health Endpoint</span><span class="val"><a href="/api/v1/health">/api/v1/health</a></span></div>
    </div>
  </main>
</body>
</html>`;
}

export function createApp() {
  const app = express();

  app.disable('x-powered-by');
  app.set('trust proxy', 1);

  app.use(
    helmet({
      crossOriginResourcePolicy: { policy: 'cross-origin' },
      contentSecurityPolicy: {
        directives: {
          defaultSrc: ["'self'"],
          styleSrc: ["'self'", "'unsafe-inline'"],
          scriptSrc: ["'self'", 'https://va.vercel-scripts.com'],
          connectSrc: ["'self'", 'https://vitals.vercel-insights.com'],
          imgSrc: ["'self'", 'data:'],
        },
      },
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

  app.get('/', (req, res) => {
    const dbReady = mongoose.connection.readyState === 1;
    const wantsHtml =
      typeof req.headers.accept === 'string' &&
      req.headers.accept.includes('text/html');
    if (wantsHtml) {
      res.set('Cache-Control', 'no-store');
      return res
        .status(200)
        .type('html')
        .send(
          renderBrowserStatusHtml({
            dbReady,
            uptimeSeconds: Math.floor(process.uptime()),
          })
        );
    }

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

  app.use('/api/v1', requestTelemetryMiddleware, apiRateLimiter, v1Routes);

  app.use(notFoundHandler);
  app.use(errorHandler);

  return app;
}
