import { z } from 'zod';
import { isValidLocalDate } from '../utils/date.js';

export const objectIdSchema = z
  .string()
  .trim()
  .regex(/^[a-fA-F0-9]{24}$/, 'Invalid identifier format.');

export const localDateSchema = z
  .string()
  .trim()
  .refine(isValidLocalDate, 'Invalid date format. Expected YYYY-MM-DD.');

export const hhmmTimeSchema = z
  .string()
  .trim()
  .regex(/^([01]\d|2[0-3]):[0-5]\d$/, 'Time must be in valid 24-hour HH:mm format.');
