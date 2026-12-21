import { z } from 'zod';
import { isValidTimezone } from '../utils/date.js';

export const registerSchema = z
  .object({
    fullName: z
      .string({ required_error: 'Full name is required.' })
      .trim()
      .min(2, 'Full name must be at least 2 characters.')
      .max(60, 'Full name must be at most 60 characters.'),
    email: z
      .string({ required_error: 'Email address is required.' })
      .trim()
      .toLowerCase()
      .email('Please enter a valid email address.')
      .max(254, 'Email address must be at most 254 characters.'),
    password: z
      .string({ required_error: 'Password is required.' })
      .min(8, 'Password must be at least 8 characters.')
      .max(128, 'Password must be at most 128 characters.'),
    confirmPassword: z
      .string({ required_error: 'Please confirm your password.' })
      .min(1, 'Please confirm your password.'),
    timezone: z
      .string()
      .trim()
      .refine(isValidTimezone, 'Invalid IANA timezone.')
      .optional(),
    heightCm: z.coerce.number().min(80).max(260).nullable().optional(),
    weightKg: z.coerce.number().min(25).max(350).nullable().optional(),
    age: z.coerce.number().int().min(12).max(110).nullable().optional(),
    gender: z.enum(['MALE', 'FEMALE', 'OTHER']).nullable().optional(),
    fitnessGoal: z.enum(['GAIN', 'LOSS', 'MAINTAIN']).nullable().optional(),
  })
  .strict()
  .superRefine((data, ctx) => {
    if (data.password !== data.confirmPassword) {
      ctx.addIssue({
        code: z.ZodIssueCode.custom,
        path: ['confirmPassword'],
        message: 'Passwords do not match.',
      });
    }
  });

const loginIdentifierRegex =
  /^(?:[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}|[A-Za-z0-9._\-]+\.[A-Za-z]{2,})$/;

export const loginSchema = z
  .object({
    email: z
      .string({ required_error: 'Email address is required.' })
      .trim()
      .toLowerCase()
      .max(254, 'Email address must be at most 254 characters.')
      .refine(
        (v) => loginIdentifierRegex.test(v),
        'Please enter a valid email address.'
      ),
    password: z
      .string({ required_error: 'Password is required.' })
      .min(1, 'Password is required.')
      .max(128, 'Password must be at most 128 characters.'),
  })
  .strict();

export const refreshTokenSchema = z
  .object({
    refreshToken: z
      .string({ required_error: 'Refresh token is required.' })
      .min(1, 'Refresh token is required.'),
  })
  .strict();

export const logoutSchema = z
  .object({
    refreshToken: z.string().min(1).optional(),
  })
  .strict();
