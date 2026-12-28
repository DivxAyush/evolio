import { z } from 'zod';
import { objectIdSchema } from './common.validator.js';

export const createGroupSchema = z
  .object({
    name: z.string().trim().min(2).max(50),
  })
  .strict();

export const lookupUserQuerySchema = z.object({
  code: z.string().trim().min(3).max(16),
});

export const inviteMemberSchema = z
  .object({
    userCode: z.string().trim().min(4).max(16).optional(),
    targetUserId: objectIdSchema.optional(),
  })
  .strict()
  .refine((v) => Boolean(v.userCode || v.targetUserId), {
    message: 'Provide a userCode or targetUserId.',
  });

export const respondInviteSchema = z
  .object({
    action: z.enum(['ACCEPT', 'DECLINE']),
  })
  .strict();
