import { z } from 'zod';
import { isValidTimezone } from '../utils/date.js';
import { localDateSchema, objectIdSchema } from './common.validator.js';

export const createPlanSchema = z
  .object({
    name: z
      .string({ required_error: 'Plan name is required.' })
      .trim()
      .min(3, 'Plan name must contain at least 3 characters.')
      .max(60, 'Plan name must be at most 60 characters.'),
    description: z
      .string()
      .trim()
      .max(500, 'Description must be at most 500 characters.')
      .optional()
      .default(''),
    durationDays: z
      .number({ required_error: 'Duration is required.', invalid_type_error: 'Duration must be a whole number.' })
      .int('Duration must be a whole number.')
      .min(1, 'Duration must be at least 1 day.')
      .max(365, 'Duration cannot exceed 365 days.'),
    startDate: localDateSchema,
    coverMediaId: objectIdSchema.nullable().optional().default(null),
    timezone: z
      .string()
      .trim()
      .refine(isValidTimezone, 'Invalid IANA timezone.')
      .optional(),
  })
  .strict();

export const updatePlanSchema = z
  .object({
    name: z
      .string()
      .trim()
      .min(3, 'Plan name must contain at least 3 characters.')
      .max(60, 'Plan name must be at most 60 characters.')
      .optional(),
    description: z
      .string()
      .trim()
      .max(500, 'Description must be at most 500 characters.')
      .optional(),
    durationDays: z
      .number({ invalid_type_error: 'Duration must be a whole number.' })
      .int('Duration must be a whole number.')
      .min(1, 'Duration must be at least 1 day.')
      .max(365, 'Duration cannot exceed 365 days.')
      .optional(),
    startDate: localDateSchema.optional(),
    coverMediaId: objectIdSchema.nullable().optional(),
    archived: z.boolean().optional(),
  })
  .strict()
  .refine((data) => Object.keys(data).length > 0, {
    message: 'At least one field must be provided.',
  });

export const listPlansQuerySchema = z
  .object({
    status: z.enum(['ACTIVE', 'UPCOMING', 'COMPLETED', 'ARCHIVED', 'ALL']).optional(),
  })
  .strict();
