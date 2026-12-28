import { AppError } from '../utils/errors.js';
import { logger } from '../utils/logger.js';

export function notFoundHandler(req, res) {
  return res.status(404).json({
    success: false,
    code: 'ROUTE_NOT_FOUND',
    message: `Route ${req.method} ${req.originalUrl} not found.`,
  });
}

export function errorHandler(err, req, res, _next) {
  if (err instanceof AppError) {
    const body = {
      success: false,
      code: err.code,
      message: err.message,
    };
    if (err.errors !== undefined) {
      body.errors = err.errors;
    }
    return res.status(err.statusCode).json(body);
  }

  if (err?.type === 'entity.too.large' || err?.status === 413) {
    return res.status(413).json({
      success: false,
      code: 'PAYLOAD_TOO_LARGE',
      message: 'Request payload exceeds the allowed size limit.',
    });
  }

  if (err?.type === 'entity.parse.failed') {
    return res.status(400).json({
      success: false,
      code: 'INVALID_JSON',
      message: 'Malformed JSON request body.',
    });
  }

  if (err?.code === 11000) {
    return res.status(409).json({
      success: false,
      code: 'CONFLICT',
      message: 'A duplicate record already exists.',
    });
  }

  logger.error('Unhandled server error', {
    method: req.method,
    path: req.originalUrl,
    errorName: err?.name,
    errorMessage: err?.message,
  });

  return res.status(500).json({
    success: false,
    code: 'INTERNAL_ERROR',
    message: 'An unexpected error occurred. Please try again later.',
  });
}
