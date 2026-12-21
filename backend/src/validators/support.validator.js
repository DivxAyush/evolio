import { z } from 'zod';

export const createSupportMessageSchema = z
  .object({
    subject: z
      .string({ required_error: 'Subject is required.' })
      .trim()
      .min(3, 'Subject must be at least 3 characters.')
      .max(100, 'Subject must be at most 100 characters.'),
    message: z
      .string({ required_error: 'Please describe your issue or message.' })
      .trim()
      .min(5, 'Message must be at least 5 characters.')
      .max(1500, 'Message must be at most 1500 characters.'),
  })
  .strict();
