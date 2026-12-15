import mongoose from 'mongoose';
import { THEME_PREFERENCES } from '../constants/index.js';

const userSchema = new mongoose.Schema(
  {
    fullName: {
      type: String,
      required: true,
      trim: true,
      minlength: 2,
      maxlength: 60,
    },
    email: {
      type: String,
      required: true,
      trim: true,
      lowercase: true,
      maxlength: 254,
    },
    passwordHash: {
      type: String,
      required: true,
      select: false,
    },
    profileMediaId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'Media',
      default: null,
    },
    timezone: {
      type: String,
      required: true,
      default: 'Asia/Kolkata',
    },
    themePreference: {
      type: String,
      enum: Object.values(THEME_PREFERENCES),
      default: THEME_PREFERENCES.SYSTEM,
    },
    notificationsEnabled: {
      type: Boolean,
      default: true,
    },
    taskRemindersEnabled: {
      type: Boolean,
      default: true,
    },
    dailyReminderEnabled: {
      type: Boolean,
      default: false,
    },
    dailyReminderTime: {
      type: String,
      default: '22:00',
    },
    notificationPrivacy: {
      type: Boolean,
      default: false,
    },
    soundEnabled: {
      type: Boolean,
      default: true,
    },
    vibrationEnabled: {
      type: Boolean,
      default: true,
    },
  },
  {
    timestamps: true,
    versionKey: false,
  }
);

userSchema.index({ email: 1 }, { unique: true });

export const User = mongoose.model('User', userSchema);
