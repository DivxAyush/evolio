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
    role: {
      type: String,
      enum: ['USER', 'ADMIN'],
      default: 'USER',
    },
    userCode: {
      type: String,
      trim: true,
      uppercase: true,
      maxlength: 16,
      default: null,
    },
    proExpiresAt: {
      type: Date,
      default: null,
    },
    webPortalAccess: {
      type: Boolean,
      default: false,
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
      default: THEME_PREFERENCES.DARK,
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
    heightCm: {
      type: Number,
      min: 80,
      max: 260,
      default: null,
    },
    weightKg: {
      type: Number,
      min: 25,
      max: 350,
      default: null,
    },
    age: {
      type: Number,
      min: 12,
      max: 110,
      default: null,
    },
    gender: {
      type: String,
      enum: ['MALE', 'FEMALE', 'OTHER', null],
      default: null,
    },
    fitnessGoal: {
      type: String,
      enum: ['GAIN', 'LOSS', 'MAINTAIN', null],
      default: null,
    },
    customCalorieTarget: {
      type: Number,
      min: 800,
      max: 10000,
      default: null,
    },
    customProteinTarget: {
      type: Number,
      min: 20,
      max: 500,
      default: null,
    },
    lastMissedAlertReadDate: {
      type: String,
      default: null,
      match: /^\d{4}-\d{2}-\d{2}$/,
    },
    adminSignupRead: {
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
userSchema.index({ userCode: 1 }, { unique: true, sparse: true });
userSchema.index({ role: 1, createdAt: -1 });
userSchema.index({ role: 1, proExpiresAt: 1 });
userSchema.index({ role: 1, adminSignupRead: 1 });

export const User = mongoose.model('User', userSchema);
