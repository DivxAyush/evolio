import mongoose from 'mongoose';
import { TASK_CATEGORIES } from '../constants/index.js';

const taskSnapshotSchema = new mongoose.Schema(
  {
    name: { type: String, required: true },
    tag: { type: String, default: '' },
    description: { type: String, default: '' },
    mediaId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'Media',
      default: null,
    },
    category: {
      type: String,
      required: true,
      enum: Object.values(TASK_CATEGORIES),
    },
    nutrition: {
      type: mongoose.Schema.Types.Mixed,
      default: null,
    },
    reminderEnabled: { type: Boolean, default: false },
    reminderTime: { type: String, default: null },
  },
  { _id: false }
);

const dailyTaskSchema = new mongoose.Schema(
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
    taskId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'Task',
      required: true,
    },
    taskVersion: {
      type: Number,
      required: true,
      min: 1,
    },
    localDate: {
      type: String,
      required: true,
      match: /^\d{4}-\d{2}-\d{2}$/,
    },
    isCompleted: {
      type: Boolean,
      required: true,
      default: false,
    },
    completedAt: {
      type: Date,
      default: null,
    },
    taskSnapshot: {
      type: taskSnapshotSchema,
      required: true,
    },
  },
  {
    timestamps: true,
    versionKey: false,
  }
);

dailyTaskSchema.index(
  { userId: 1, planId: 1, taskId: 1, localDate: 1 },
  { unique: true }
);
dailyTaskSchema.index({ userId: 1, planId: 1, localDate: 1 });
dailyTaskSchema.index({
  userId: 1,
  localDate: 1,
  isCompleted: 1,
  'taskSnapshot.category': 1,
});

export const DailyTask = mongoose.model('DailyTask', dailyTaskSchema);
