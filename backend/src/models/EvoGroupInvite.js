import mongoose from 'mongoose';

const evoGroupInviteSchema = new mongoose.Schema(
  {
    groupId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'EvoGroup',
      required: true,
      index: true,
    },
    inviterId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
    },
    inviteeId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      index: true,
    },
    status: {
      type: String,
      enum: ['PENDING', 'ACCEPTED', 'DECLINED'],
      default: 'PENDING',
    },
  },
  {
    timestamps: true,
    versionKey: false,
  }
);

evoGroupInviteSchema.index({ groupId: 1, inviteeId: 1 }, { unique: true });
evoGroupInviteSchema.index({ inviteeId: 1, status: 1, createdAt: -1 });

export const EvoGroupInvite = mongoose.model(
  'EvoGroupInvite',
  evoGroupInviteSchema
);
