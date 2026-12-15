import mongoose from 'mongoose';

const taskSchema = new mongoose.Schema(
  {
    userId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      index: true,
    },
    planId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'Plan',
      required: true,
      index: true,
    },
    currentVersion: {
      type: Number,
      required: true,
      min: 1,
      default: 1,
    },
    reminderEnabled: {
      type: Boolean,
      default: false,
    },
    reminderTime: {
      type: String,
      default: null,
    },
    archivedAt: {
      type: Date,
      default: null,
    },
    archivedEffectiveDate: {
      type: String,
      default: null,
      match: /^\d{4}-\d{2}-\d{2}$/,
    },
  },
  {
    timestamps: true,
    versionKey: false,
  }
);

taskSchema.index({ userId: 1, planId: 1, archivedAt: 1 });

export const Task = mongoose.model('Task', taskSchema);
