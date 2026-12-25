import { performance } from 'node:perf_hooks';
import { track } from '@vercel/analytics/server';
import { metric, waitUntil } from '@vercel/functions';
import { logger } from './logger.js';

const IS_TEST = process.env.NODE_ENV === 'test';
const IS_VERCEL = Boolean(process.env.VERCEL);

function normalizeRouteTag(req) {
  const base = req.baseUrl || '';
  const routePath = typeof req.route?.path === 'string' ? req.route.path : '';
  const combined = `${base}${routePath}` || req.path || '/';
  // Collapse any unmatched 24-hex ObjectIds or numeric segments to keep tag cardinality bounded.
  return combined
    .replace(/\/[a-f0-9]{24}(?=\/|$)/gi, '/:id')
    .replace(/\/\d+(?=\/|$)/g, '/:num');
}

function statusClassTag(statusCode) {
  if (statusCode >= 500) return '5xx';
  if (statusCode >= 400) return '4xx';
  if (statusCode >= 300) return '3xx';
  return '2xx';
}

/**
 * Emits a bounded-cardinality Vercel Custom Metric synchronously (no-op locally).
 */
export function recordMetric(name, value = 1, tags = {}) {
  if (IS_TEST) return;
  try {
    metric(name, value, tags);
  } catch {
    // Custom Metrics are safely ignored when unsupported in local/Hobby runtimes.
  }
}

/**
 * Sends a non-blocking server-side Vercel Web Analytics event via waitUntil().
 */
export function trackServerEvent(eventName, properties = {}, req = null) {
  if (IS_TEST || !IS_VERCEL) return;
  try {
    const options = req?.headers ? { headers: req.headers } : undefined;
    const promise = track(eventName, properties, options).catch(() => {});
    waitUntil(promise);
  } catch {
    // Never let analytics failures impact API responses.
  }
}

/**
 * Express middleware that measures request duration, records Vercel Custom Metrics,
 * and logs slow endpoints (>= 1000 ms) for Vercel Observability.
 */
export function requestTelemetryMiddleware(req, res, next) {
  const path = req.originalUrl || req.url || '/';
  if (
    path === '/healthz' ||
    path === '/api/v1/healthz' ||
    path === '/api/v1/keep-alive'
  ) {
    return next();
  }

  const startedAt = performance.now();
  res.on('finish', () => {
    const durationMs = Math.round((performance.now() - startedAt) * 10) / 10;
    const route = normalizeRouteTag(req);
    const statusClass = statusClassTag(res.statusCode);
    const tags = {
      method: req.method,
      route,
      status_class: statusClass,
    };

    recordMetric('api.requests', 1, tags);
    recordMetric('api.duration_ms', durationMs, tags);

    if (durationMs >= 1000) {
      logger.warn('Slow API request', {
        method: req.method,
        route,
        statusCode: res.statusCode,
        durationMs,
      });
    }
  });

  return next();
}
