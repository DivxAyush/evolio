import mongoose from 'mongoose';

const aiUsageSchema = new mongoose.Schema(
  {
    scope: {
      type: String,
      required: true,
      enum: ['USER', 'GLOBAL'],
    },
    userId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      default: null,
    },
    quotaDate: {
      type: String,
      required: true,
      match: /^\d{4}-\d{2}-\d{2}$/,
    },
    requestCount: {
      type: Number,
      required: true,
      default: 0,
      min: 0,
    },
  },
  {
    timestamps: true,
    versionKey: false,
  }
);

aiUsageSchema.index(
  { scope: 1, userId: 1, quotaDate: 1 },
  {
    unique: true,
    partialFilterExpression: { scope: 'USER' },
  }
);
aiUsageSchema.index(
  { scope: 1, quotaDate: 1 },
  {
    unique: true,
    partialFilterExpression: { scope: 'GLOBAL' },
  }
);
aiUsageSchema.index(
  { createdAt: 1 },
  { expireAfterSeconds: 30 * 24 * 60 * 60 }
);

export const AiUsage = mongoose.model('AiUsage', aiUsageSchema);
