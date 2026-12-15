import { z } from 'zod';
import { TASK_CATEGORIES } from '../constants/index.js';
import { hhmmTimeSchema, objectIdSchema } from './common.validator.js';

const nutritionInputSchema = z
  .object({
    calories: z
      .number({ invalid_type_error: 'Calories must be a valid number.' })
      .finite('Calories must be finite.')
      .min(0, 'Calories cannot be negative.')
      .max(10000, 'Calories cannot exceed 10,000.')
      .nullable()
      .optional(),
    proteinGrams: z
      .number({ invalid_type_error: 'Protein must be a valid number.' })
      .finite('Protein must be finite.')
      .min(0, 'Protein cannot be negative.')
      .max(1000, 'Protein cannot exceed 1,000g.')
      .nullable()
      .optional(),
    carbsGrams: z
      .number({ invalid_type_error: 'Carbohydrates must be a valid number.' })
      .finite('Carbohydrates must be finite.')
      .min(0, 'Carbohydrates cannot be negative.')
      .max(2000, 'Carbohydrates cannot exceed 2,000g.')
      .nullable()
      .optional(),
    fatGrams: z
      .number({ invalid_type_error: 'Fat must be a valid number.' })
      .finite('Fat must be finite.')
      .min(0, 'Fat cannot be negative.')
      .max(1000, 'Fat cannot exceed 1,000g.')
      .nullable()
      .optional(),
    isEstimated: z.boolean().optional().default(false),
    source: z.enum(['MANUAL', 'AI_GROQ']).optional().default('MANUAL'),
  })
  .strict();

function validateTaskReminderAndNutrition(data, ctx) {
  if (data.reminderEnabled === true && !data.reminderTime) {
    ctx.addIssue({
      code: z.ZodIssueCode.custom,
      path: ['reminderTime'],
      message: 'Reminder time is required when daily reminder is enabled.',
    });
  }
}

export const createTaskSchema = z
  .object({
    name: z
      .string({ required_error: 'Task name is required.' })
      .trim()
      .min(2, 'Task name must contain at least 2 characters.')
      .max(80, 'Task name must be at most 80 characters.'),
    tag: z
      .string()
      .trim()
      .max(30, 'Tag must be at most 30 characters.')
      .optional()
      .default(''),
    description: z
      .string()
      .trim()
      .max(1000, 'Details must be at most 1,000 characters.')
      .optional()
      .default(''),
    category: z.enum(Object.values(TASK_CATEGORIES), {
      required_error: 'Category is required.',
      invalid_type_error: 'Category must be FOOD or DAILY_HABIT.',
    }),
    mediaId: objectIdSchema.nullable().optional().default(null),
    nutrition: nutritionInputSchema.nullable().optional().default(null),
    reminderEnabled: z.boolean().optional().default(false),
    reminderTime: hhmmTimeSchema.nullable().optional().default(null),
  })
  .strict()
  .superRefine(validateTaskReminderAndNutrition);

export const updateTaskSchema = z
  .object({
    name: z
      .string()
      .trim()
      .min(2, 'Task name must contain at least 2 characters.')
      .max(80, 'Task name must be at most 80 characters.')
      .optional(),
    tag: z
      .string()
      .trim()
      .max(30, 'Tag must be at most 30 characters.')
      .optional(),
    description: z
      .string()
      .trim()
      .max(1000, 'Details must be at most 1,000 characters.')
      .optional(),
    category: z.enum(Object.values(TASK_CATEGORIES)).optional(),
    mediaId: objectIdSchema.nullable().optional(),
    nutrition: nutritionInputSchema.nullable().optional(),
    reminderEnabled: z.boolean().optional(),
    reminderTime: hhmmTimeSchema.nullable().optional(),
  })
  .strict()
  .refine((data) => Object.keys(data).length > 0, {
    message: 'At least one field must be provided.',
  })
  .superRefine(validateTaskReminderAndNutrition);
