import { z } from 'zod';
import { localDateSchema } from './common.validator.js';

export const routePointSchema = z.object({
  lat: z.number().min(-90).max(90),
  lng: z.number().min(-180).max(180),
  ts: z.number().int().nonnegative(),
  speed: z.number().min(0).max(50).default(0),
});

export const runSplitSchema = z.object({
  km: z.number().int().min(1).max(300),
  durationSeconds: z.number().int().min(1).max(86400),
  paceSecondsPerKm: z.number().int().min(60).max(3600),
});

export const createRunSchema = z
  .object({
    clientRunId: z.string().trim().min(4).max(120),
    title: z.string().trim().min(1).max(80).optional(),
    activityType: z.enum(['RUN', 'WALK']).default('RUN'),
    steps: z.number().int().min(0).max(200000).default(0),
    localDate: localDateSchema.optional(),
    startedAt: z.string().datetime(),
    endedAt: z.string().datetime(),
    durationSeconds: z.number().int().min(1).max(86400),
    movingSeconds: z.number().int().min(1).max(86400),
    distanceMeters: z.number().min(10).max(300000),
    avgPaceSecondsPerKm: z.number().min(0).max(3600).default(0),
    bestPaceSecondsPerKm: z.number().min(0).max(3600).default(0),
    caloriesBurned: z.number().int().min(0).max(10000).default(0),
    elevationGainMeters: z.number().min(0).max(30000).default(0),
    maxElevationMeters: z.number().min(-500).max(10000).default(0),
    ignoredVehicleSeconds: z.number().int().min(0).max(86400).default(0),
    splits: z.array(runSplitSchema).max(250).default([]),
    routePoints: z.array(routePointSchema).max(3000).default([]),
  })
  .strict();

export const runsQuerySchema = z.object({
  date: localDateSchema.optional(),
  limit: z.coerce.number().int().min(1).max(100).default(30),
});

export const runsCalendarQuerySchema = z.object({
  year: z.coerce.number().int().min(2020).max(2100).optional(),
  month: z.coerce.number().int().min(1).max(12).optional(),
});

export const runsDashboardQuerySchema = z.object({
  date: localDateSchema.optional(),
  year: z.coerce.number().int().min(2020).max(2100).optional(),
  month: z.coerce.number().int().min(1).max(12).optional(),
});

export const syncStepsSchema = z
  .object({
    localDate: localDateSchema.optional(),
    steps: z.number().int().min(0).max(200000),
  })
  .strict();
