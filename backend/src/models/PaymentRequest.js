import mongoose from 'mongoose';

const paymentRequestSchema = new mongoose.Schema(
  {
    userId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      index: true,
    },
    amountInr: {
      type: Number,
      required: true,
      min: 1,
      default: 30,
    },
    durationDays: {
      type: Number,
      required: true,
      min: 1,
      default: 30,
    },
    utr: {
      type: String,
      required: true,
      trim: true,
      uppercase: true,
      minlength: 6,
      maxlength: 32,
    },
    paymentApp: {
      type: String,
      enum: ['GPAY', 'PHONEPE', 'PAYTM', 'UPI', 'QR'],
      default: 'UPI',
    },
    status: {
      type: String,
      enum: ['PENDING', 'APPROVED', 'REJECTED'],
      default: 'PENDING',
      index: true,
    },
    rejectionReason: {
      type: String,
      trim: true,
      maxlength: 200,
      default: '',
    },
    reviewedBy: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      default: null,
    },
    reviewedAt: {
      type: Date,
      default: null,
    },
    adminRead: {
      type: Boolean,
      default: false,
    },
  },
  {
    timestamps: true,
    versionKey: false,
  }
);

paymentRequestSchema.index({ utr: 1 }, { unique: true });
paymentRequestSchema.index({ userId: 1, createdAt: -1 });
paymentRequestSchema.index({ status: 1, createdAt: -1 });
paymentRequestSchema.index({ adminRead: 1 });
paymentRequestSchema.index({ createdAt: -1 });

export const PaymentRequest = mongoose.model('PaymentRequest', paymentRequestSchema);
