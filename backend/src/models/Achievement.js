import mongoose from 'mongoose';
import { ACHIEVEMENT_STATUS } from '../constants/index.js';

const achievementSchema = new mongoose.Schema(
  {
    userId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
    },
    planId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'Plan',
      required: true,
    },
    localDate: {
      type: String,
      required: true,
      match: /^\d{4}-\d{2}-\d{2}$/,
    },
    totalTasks: {
      type: Number,
      required: true,
      min: 1,
    },
    completedTasks: {
      type: Number,
      required: true,
      min: 0,
    },
    missedTasks: {
      type: Number,
      required: true,
      min: 0,
    },
    status: {
      type: String,
      required: true,
      enum: Object.values(ACHIEVEMENT_STATUS),
    },
    evaluatedAt: {
      type: Date,
      required: true,
      default: () => new Date(),
    },
  },
  {
    timestamps: true,
    versionKey: false,
  }
);

achievementSchema.index({ userId: 1, planId: 1, localDate: 1 }, { unique: true });
achievementSchema.index({ userId: 1, localDate: 1 });

export const Achievement = mongoose.model('Achievement', achievementSchema);
