import { z } from 'zod';
import { MEDIA_PURPOSES } from '../constants/index.js';

export const foodItemResponseSchema = z.object({
  name: z.string().trim().min(1).max(80),
  quantity: z.number().finite().positive().max(1000),
  unit: z.string().trim().min(1).max(30),
  weightGrams: z.number().finite().positive().max(5000),
  calories: z.number().finite().min(0).max(10000),
  proteinGrams: z.number().finite().min(0).max(1000),
  carbsGrams: z.number().finite().min(0).max(2000),
  fatGrams: z.number().finite().min(0).max(1000),
});

export const groqFoodResponseSchema = z
  .object({
    isFood: z.boolean(),
    isEstimated: z.boolean().default(true),
    mealName: z.string().trim().max(80).default(''),
    foodItems: z.array(foodItemResponseSchema).max(20).default([]),
    notes: z.array(z.string().trim().max(300)).max(10).default([]),
  })
  .superRefine((data, ctx) => {
    if (data.isFood) {
      if (!data.mealName || data.mealName.trim().length === 0) {
        ctx.addIssue({
          code: z.ZodIssueCode.custom,
          path: ['mealName'],
          message: 'mealName is required when isFood is true.',
        });
      }
      if (data.foodItems.length === 0) {
        ctx.addIssue({
          code: z.ZodIssueCode.custom,
          path: ['foodItems'],
          message: 'At least one food item is required when isFood is true.',
        });
      }
    }
  });

export const mediaUploadBodySchema = z
  .object({
    purpose: z.enum(Object.values(MEDIA_PURPOSES)).default(MEDIA_PURPOSES.TASK),
  })
  .strict();
