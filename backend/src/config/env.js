import dotenv from 'dotenv';
import { z } from 'zod';
import { IANAZone } from 'luxon';

dotenv.config({ quiet: true });

const envSchema = z.object({
  NODE_ENV: z.enum(['development', 'test', 'production']).default('development'),
  HOST: z.string().trim().min(1).default('0.0.0.0'),
  PORT: z.coerce.number().int().min(1).max(65535).default(5000),

  MONGODB_URI: z.string().trim().optional().default(''),

  JWT_ACCESS_SECRET: z.string().optional().default(''),
  JWT_REFRESH_SECRET: z.string().optional().default(''),
  JWT_ACCESS_EXPIRY: z.string().trim().min(2).default('15m'),
  JWT_REFRESH_EXPIRY: z.string().trim().min(2).default('7d'),

  CLOUDINARY_CLOUD_NAME: z.string().trim().optional().default(''),
  CLOUDINARY_API_KEY: z.string().trim().optional().default(''),
  CLOUDINARY_API_SECRET: z.string().trim().optional().default(''),
  CLOUDINARY_FOLDER: z.string().trim().min(1).default('evolio'),
  CLOUDINARY_DELIVERY_TYPE: z
    .enum(['authenticated', 'private'])
    .default('authenticated'),

  MAX_IMAGE_SIZE_MB: z.coerce.number().positive().max(20).default(5),
  MAX_IMAGE_WIDTH: z.coerce.number().int().min(256).max(4096).default(1280),
  MAX_IMAGE_HEIGHT: z.coerce.number().int().min(256).max(4096).default(1280),

  GROQ_API_KEY: z.string().trim().optional().default(''),
  GROQ_MODEL: z
    .string()
    .trim()
    .min(1)
    .default('meta-llama/llama-4-scout-17b-16e-instruct'),
  AI_FREE_DAILY_LIMIT: z.coerce.number().int().min(1).max(100).default(2),
  AI_PRO_DAILY_LIMIT: z.coerce.number().int().min(1).max(500).default(20),
  AI_SCAN_DAILY_LIMIT: z.coerce.number().int().min(1).max(500).default(20),
  AI_GLOBAL_DAILY_LIMIT: z.coerce.number().int().min(1).max(10000).default(2000),
  AI_REQUEST_TIMEOUT_MS: z.coerce.number().int().min(3000).max(120000).default(30000),

  DEFAULT_TIMEZONE: z
    .string()
    .trim()
    .refine((tz) => IANAZone.isValidZone(tz), 'Invalid DEFAULT_TIMEZONE IANA zone')
    .default('Asia/Kolkata'),
  MAX_PLAN_DURATION_DAYS: z.coerce.number().int().min(1).max(365).default(365),

  ADMIN_EMAIL: z.string().trim().optional().default(''),
  ADMIN_PASSWORD: z.string().optional().default(''),
  ADMIN_NAME: z.string().trim().optional().default('Evolio Admin'),
  PASSWORD_ENCRYPTION_KEY: z.string().optional().default(''),

  UPI_VPA: z.string().trim().optional().default('trivon@upi'),
  UPI_PAYEE_NAME: z.string().trim().optional().default('Trivon Evolio'),
  PRO_PRICE_INR: z.coerce.number().int().min(1).max(100000).default(39),
  PRO_DURATION_DAYS: z.coerce.number().int().min(1).max(365).default(30),
  PRO_YEARLY_PRICE_INR: z.coerce.number().int().min(1).max(100000).default(299),
  PRO_YEARLY_DURATION_DAYS: z.coerce.number().int().min(1).max(730).default(365),
  TERMS_URL: z.string().trim().optional().default('https://evolio.in/terms'),
  PRIVACY_URL: z.string().trim().optional().default('https://evolio.in/privacy'),

  CORS_ORIGIN: z.string().trim().optional().default(''),
});

export function parseEnv(rawEnv = process.env) {
  const parsed = envSchema.safeParse(rawEnv);
  if (!parsed.success) {
    const details = parsed.error.issues
      .map((i) => `${i.path.join('.')}: ${i.message}`)
      .join('; ');
    throw new Error(`Invalid environment configuration: ${details}`);
  }
  return parsed.data;
}

export function assertStartupEnv(config) {
  const missing = [];
  if (!config.MONGODB_URI) missing.push('MONGODB_URI');
  if (!config.JWT_ACCESS_SECRET || config.JWT_ACCESS_SECRET.length < 32) {
    missing.push('JWT_ACCESS_SECRET (minimum 32 characters)');
  }
  if (!config.JWT_REFRESH_SECRET || config.JWT_REFRESH_SECRET.length < 32) {
    missing.push('JWT_REFRESH_SECRET (minimum 32 characters)');
  }
  if (
    config.JWT_ACCESS_SECRET &&
    config.JWT_REFRESH_SECRET &&
    config.JWT_ACCESS_SECRET === config.JWT_REFRESH_SECRET
  ) {
    throw new Error('JWT_ACCESS_SECRET and JWT_REFRESH_SECRET must be distinct.');
  }
  if (missing.length > 0) {
    throw new Error(`Missing required environment variables: ${missing.join(', ')}`);
  }
}

export const env = parseEnv();
