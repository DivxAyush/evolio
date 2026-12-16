import { z } from 'zod';
import { THEME_PREFERENCES } from '../constants/index.js';
import { isValidTimezone } from '../utils/date.js';
import { hhmmTimeSchema, objectIdSchema } from './common.validator.js';

export const updateProfileSchema = z
  .object({
    fullName: z
      .string()
      .trim()
      .min(2, 'Full name must be at least 2 characters.')
      .max(60, 'Full name must be at most 60 characters.')
      .optional(),
    timezone: z
      .string()
      .trim()
      .refine(isValidTimezone, 'Invalid IANA timezone.')
      .optional(),
    profileMediaId: objectIdSchema.nullable().optional(),
    heightCm: z.coerce.number().min(80, 'Height must be at least 80 cm.').max(260, 'Height must be at most 260 cm.').nullable().optional(),
    weightKg: z.coerce.number().min(25, 'Weight must be at least 25 kg.').max(350, 'Weight must be at most 350 kg.').nullable().optional(),
    age: z.coerce.number().int().min(12, 'Age must be at least 12.').max(110, 'Age must be at most 110.').nullable().optional(),
    gender: z.enum(['MALE', 'FEMALE', 'OTHER']).nullable().optional(),
    fitnessGoal: z.enum(['GAIN', 'LOSS', 'MAINTAIN']).nullable().optional(),
    customCalorieTarget: z.coerce.number().int().min(800, 'Calories target must be 800–10000.').max(10000, 'Calories target must be 800–10000.').nullable().optional(),
    customProteinTarget: z.coerce.number().int().min(20, 'Protein target must be 20–500g.').max(500, 'Protein target must be 20–500g.').nullable().optional(),
  })
  .strict()
  .refine((data) => Object.keys(data).length > 0, {
    message: 'At least one field must be provided.',
  });

export const updatePreferencesSchema = z
  .object({
    themePreference: z.enum(Object.values(THEME_PREFERENCES)).optional(),
    notificationsEnabled: z.boolean().optional(),
    taskRemindersEnabled: z.boolean().optional(),
    dailyReminderEnabled: z.boolean().optional(),
    dailyReminderTime: hhmmTimeSchema.optional(),
    notificationPrivacy: z.boolean().optional(),
    soundEnabled: z.boolean().optional(),
    vibrationEnabled: z.boolean().optional(),
  })
  .strict()
  .refine((data) => Object.keys(data).length > 0, {
    message: 'At least one preference must be provided.',
  });

export const changePasswordSchema = z
  .object({
    currentPassword: z
      .string({ required_error: 'Current password is required.' })
      .min(1, 'Current password is required.')
      .max(128),
    newPassword: z
      .string({ required_error: 'New password is required.' })
      .min(8, 'New password must be at least 8 characters.')
      .max(128, 'New password must be at most 128 characters.'),
    confirmPassword: z
      .string({ required_error: 'Please confirm your new password.' })
      .min(1, 'Please confirm your new password.'),
  })
  .strict()
  .superRefine((data, ctx) => {
    if (data.newPassword === data.currentPassword) {
      ctx.addIssue({
        code: z.ZodIssueCode.custom,
        path: ['newPassword'],
        message: 'New password must be different from your current password.',
      });
    }
    if (data.newPassword !== data.confirmPassword) {
      ctx.addIssue({
        code: z.ZodIssueCode.custom,
        path: ['confirmPassword'],
        message: 'Passwords do not match.',
      });
    }
  });

export const deleteAccountSchema = z
  .object({
    password: z
      .string({ required_error: 'Password confirmation is required.' })
      .min(1, 'Password confirmation is required.')
      .max(128),
  })
  .strict();
