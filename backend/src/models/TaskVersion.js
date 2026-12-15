import mongoose from 'mongoose';
import { TASK_CATEGORIES } from '../constants/index.js';

const nutritionSchema = new mongoose.Schema(
  {
    calories: { type: Number, min: 0, max: 10000, default: null },
    proteinGrams: { type: Number, min: 0, max: 1000, default: null },
    carbsGrams: { type: Number, min: 0, max: 2000, default: null },
    fatGrams: { type: Number, min: 0, max: 1000, default: null },
    isEstimated: { type: Boolean, default: false },
    source: {
      type: String,
      enum: ['MANUAL', 'AI_GROQ'],
      default: 'MANUAL',
    },
  },
  { _id: false }
);

const taskVersionSchema = new mongoose.Schema(
  {
    taskId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'Task',
      required: true,
    },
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
    version: {
      type: Number,
      required: true,
      min: 1,
    },
    name: {
      type: String,
      required: true,
      trim: true,
      minlength: 2,
      maxlength: 80,
    },
    tag: {
      type: String,
      trim: true,
      maxlength: 30,
      default: '',
    },
    description: {
      type: String,
      trim: true,
      maxlength: 1000,
      default: '',
    },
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
      type: nutritionSchema,
      default: null,
    },
    effectiveFromDate: {
      type: String,
      required: true,
      match: /^\d{4}-\d{2}-\d{2}$/,
    },
    effectiveToDate: {
      type: String,
      default: null,
      match: /^\d{4}-\d{2}-\d{2}$/,
    },
  },
  {
    timestamps: { createdAt: true, updatedAt: false },
    versionKey: false,
  }
);

taskVersionSchema.index({ taskId: 1, version: 1 }, { unique: true });
taskVersionSchema.index({
  userId: 1,
  planId: 1,
  effectiveFromDate: 1,
  effectiveToDate: 1,
});
taskVersionSchema.index({ taskId: 1, effectiveFromDate: 1, effectiveToDate: 1 });

export const TaskVersion = mongoose.model('TaskVersion', taskVersionSchema);
