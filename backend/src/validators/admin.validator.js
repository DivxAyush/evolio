import { z } from 'zod';
import { objectIdSchema } from './common.validator.js';

export const adminUsersQuerySchema = z
  .object({
    search: z.string().trim().max(100).optional(),
    filter: z.enum(['ALL', 'PRO', 'FREE']).optional().default('ALL'),
  })
  .strict();

export const adminUserIdParamSchema = z.object({
  userId: objectIdSchema,
});

export const adminToggleProSchema = z
  .object({
    grant: z.boolean(),
    durationDays: z.coerce.number().int().min(1).max(365).optional(),
  })
  .strict();

export const adminPaymentsQuerySchema = z
  .object({
    status: z
      .enum(['ALL', 'PENDING', 'APPROVED', 'REJECTED'])
      .optional()
      .default('ALL'),
  })
  .strict();

export const adminPaymentIdParamSchema = z.object({
  paymentId: objectIdSchema,
});

export const adminReviewPaymentSchema = z
  .object({
    action: z.enum(['APPROVE', 'REJECT']),
    rejectionReason: z.string().trim().max(200).optional().default(''),
  })
  .strict();

export const adminSupportIdParamSchema = z.object({
  messageId: objectIdSchema,
});

export const adminReplySupportSchema = z
  .object({
    adminReply: z
      .string({ required_error: 'Reply message is required.' })
      .trim()
      .min(1, 'Reply message cannot be empty.')
      .max(1500),
    status: z.enum(['OPEN', 'RESOLVED']).optional().default('RESOLVED'),
  })
  .strict();
