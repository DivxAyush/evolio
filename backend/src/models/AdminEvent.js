import mongoose from 'mongoose';

const adminEventSchema = new mongoose.Schema(
  {
    type: {
      type: String,
      enum: ['USER_DELETED'],
      required: true,
      index: true,
    },
    targetUserId: {
      type: String,
      required: true,
      trim: true,
    },
    fullName: {
      type: String,
      default: 'Deleted User',
      trim: true,
    },
    email: {
      type: String,
      default: '',
      trim: true,
    },
    actor: {
      type: String,
      enum: ['SELF', 'ADMIN'],
      default: 'SELF',
    },
    adminRead: {
      type: Boolean,
      default: false,
      index: true,
    },
  },
  {
    timestamps: true,
  }
);

adminEventSchema.index({ type: 1, createdAt: -1 });

export const AdminEvent = mongoose.model('AdminEvent', adminEventSchema);
