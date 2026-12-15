import mongoose from 'mongoose';

const foodLogSchema = new mongoose.Schema(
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
    },
    name: {
      type: String,
      required: true,
      trim: true,
      minlength: 2,
      maxlength: 80,
    },
    notes: {
      type: String,
      trim: true,
      maxlength: 500,
      default: '',
    },
    calories: {
      type: Number,
      required: true,
      min: 0,
      max: 10000,
    },
    proteinGrams: {
      type: Number,
      min: 0,
      max: 1000,
      default: 0,
    },
    carbsGrams: {
      type: Number,
      min: 0,
      max: 2000,
      default: 0,
    },
    fatGrams: {
      type: Number,
      min: 0,
      max: 1000,
      default: 0,
    },
    mediaId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'Media',
      default: null,
    },
    source: {
      type: String,
      enum: ['MANUAL', 'AI_GROQ'],
      default: 'MANUAL',
    },
    loggedAt: {
      type: Date,
      default: Date.now,
    },
  },
  {
    timestamps: true,
    versionKey: false,
  }
);

foodLogSchema.index({ userId: 1, localDate: 1, loggedAt: -1 });

export const FoodLog = mongoose.model('FoodLog', foodLogSchema);
