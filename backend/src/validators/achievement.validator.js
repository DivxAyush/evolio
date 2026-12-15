import { z } from 'zod';
import { objectIdSchema } from './common.validator.js';

export const achievementSummaryQuerySchema = z
  .object({
    planId: objectIdSchema.optional(),
  })
  .strict();

export const achievementCalendarQuerySchema = z
  .object({
    planId: objectIdSchema.optional(),
    year: z.coerce.number().int().min(2000).max(2100),
    month: z.coerce.number().int().min(1).max(12),
  })
  .strict();

export const achievementDayQuerySchema = z
  .object({
    planId: objectIdSchema.optional(),
  })
  .strict();
