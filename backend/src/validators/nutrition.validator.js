import { z } from 'zod';
import { localDateSchema, objectIdSchema } from './common.validator.js';

export const nutritionDailyQuerySchema = z
  .object({
    date: localDateSchema.optional(),
  })
  .strict();

export const nutritionCalendarQuerySchema = z
  .object({
    year: z.coerce.number().int().min(2020).max(2100),
    month: z.coerce.number().int().min(1).max(12),
  })
  .strict();

export const createFoodLogSchema = z
  .object({
    localDate: localDateSchema.optional(),
    name: z
      .string({ required_error: 'Meal name is required.' })
      .trim()
      .min(2, 'Meal name must be at least 2 characters.')
      .max(80, 'Meal name must be at most 80 characters.'),
    notes: z.string().trim().max(500).optional().default(''),
    calories: z.coerce
      .number({ required_error: 'Calories is required.' })
      .min(0, 'Calories cannot be negative.')
      .max(10000, 'Calories is too large.'),
    proteinGrams: z.coerce
      .number()
      .min(0, 'Protein cannot be negative.')
      .max(1000)
      .optional()
      .default(0),
    carbsGrams: z.coerce
      .number()
      .min(0, 'Carbs cannot be negative.')
      .max(2000)
      .optional()
      .default(0),
    fatGrams: z.coerce
      .number()
      .min(0, 'Fat cannot be negative.')
      .max(1000)
      .optional()
      .default(0),
    mediaId: objectIdSchema.nullable().optional(),
    source: z.enum(['MANUAL', 'AI_GROQ']).optional().default('MANUAL'),
  })
  .strict();

export const foodLogIdParamSchema = z.object({
  logId: objectIdSchema,
});
