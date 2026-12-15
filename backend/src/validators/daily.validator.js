import { z } from 'zod';
import { objectIdSchema } from './common.validator.js';

export const dailyQuerySchema = z
  .object({
    planId: objectIdSchema.optional(),
  })
  .strict();

export const setCompletionSchema = z
  .object({
    isCompleted: z.boolean({
      required_error: 'isCompleted is required.',
      invalid_type_error: 'isCompleted must be a boolean.',
    }),
    planId: objectIdSchema.optional(),
  })
  .strict();
