import { ValidationError } from '../utils/errors.js';

function formatZodIssues(issues) {
  return issues.map((issue) => ({
    field: issue.path.length > 0 ? issue.path.join('.') : '_root',
    message: issue.message,
  }));
}

export function validate({ body, query, params } = {}) {
  return (req, _res, next) => {
    try {
      const errors = [];

      if (params) {
        const result = params.safeParse(req.params);
        if (!result.success) {
          errors.push(...formatZodIssues(result.error.issues));
        } else {
          req.params = result.data;
        }
      }

      if (query) {
        const result = query.safeParse(req.query);
        if (!result.success) {
          errors.push(...formatZodIssues(result.error.issues));
        } else {
          req.query = result.data;
        }
      }

      if (body) {
        const result = body.safeParse(req.body);
        if (!result.success) {
          errors.push(...formatZodIssues(result.error.issues));
        } else {
          req.body = result.data;
        }
      }

      if (errors.length > 0) {
        return next(new ValidationError('Please check the highlighted fields.', errors));
      }

      return next();
    } catch (err) {
      return next(err);
    }
  };
}
