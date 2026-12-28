import mongoose from 'mongoose';

const dailyStepLogSchema = new mongoose.Schema(
  {
    userId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      index: true,
    },
    localDate: {
      type: String,
      required: true,
      match: /^\d{4}-\d{2}-\d{2}$/,
      index: true,
    },
    steps: {
      type: Number,
      default: 0,
      min: 0,
    },
    distanceMeters: {
      type: Number,
      default: 0,
      min: 0,
    },
  },
  {
    timestamps: true,
    versionKey: false,
  }
);

dailyStepLogSchema.index({ userId: 1, localDate: 1 }, { unique: true });
dailyStepLogSchema.index({ localDate: 1, steps: -1 });

export const DailyStepLog = mongoose.model('DailyStepLog', dailyStepLogSchema);
