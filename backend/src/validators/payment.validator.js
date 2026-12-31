import { z } from 'zod';

export const submitUpiPaymentSchema = z
  .object({
    utr: z
      .string({ required_error: 'UTR / Reference number is required.' })
      .trim()
      .toUpperCase()
      .regex(
        /^[A-Z0-9]{8,30}$/,
        'Enter a valid 8–30 character alphanumeric UTR / reference ID.'
      ),
    paymentApp: z
      .enum(['GPAY', 'PHONEPE', 'PAYTM', 'UPI', 'QR'])
      .optional()
      .default('UPI'),
    planId: z
      .enum(['MONTHLY', 'YEARLY'])
      .optional()
      .default('MONTHLY'),
  })
  .strict();
