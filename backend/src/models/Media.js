import mongoose from 'mongoose';
import { MEDIA_LIFECYCLE, MEDIA_PURPOSES } from '../constants/index.js';

const mediaSchema = new mongoose.Schema(
  {
    userId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      index: true,
    },
    publicId: {
      type: String,
      required: true,
    },
    assetId: {
      type: String,
      default: null,
    },
    resourceType: {
      type: String,
      required: true,
      default: 'image',
    },
    deliveryType: {
      type: String,
      required: true,
      enum: ['authenticated', 'private'],
      default: 'authenticated',
    },
    format: {
      type: String,
      required: true,
    },
    width: {
      type: Number,
      required: true,
    },
    height: {
      type: Number,
      required: true,
    },
    bytes: {
      type: Number,
      required: true,
    },
    purpose: {
      type: String,
      required: true,
      enum: Object.values(MEDIA_PURPOSES),
    },
    lifecycleStatus: {
      type: String,
      required: true,
      enum: Object.values(MEDIA_LIFECYCLE),
      default: MEDIA_LIFECYCLE.ACTIVE,
    },
  },
  {
    timestamps: true,
    versionKey: false,
  }
);

mediaSchema.index({ publicId: 1 }, { unique: true });
mediaSchema.index({ userId: 1, lifecycleStatus: 1 });

export const Media = mongoose.model('Media', mediaSchema);
