import mongoose from 'mongoose';

const routePointSchema = new mongoose.Schema(
  {
    lat: { type: Number, required: true },
    lng: { type: Number, required: true },
    ts: { type: Number, required: true }, // unix ms
    speed: { type: Number, default: 0 }, // m/s
  },
  { _id: false }
);

const runSplitSchema = new mongoose.Schema(
  {
    km: { type: Number, required: true },
    durationSeconds: { type: Number, required: true },
    paceSecondsPerKm: { type: Number, required: true },
  },
  { _id: false }
);

const runSchema = new mongoose.Schema(
  {
    userId: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      index: true,
    },
    clientRunId: {
      type: String,
      required: true,
      trim: true,
      maxlength: 120,
    },
    title: {
      type: String,
      trim: true,
      maxlength: 80,
      default: 'Morning Run',
    },
    activityType: {
      type: String,
      enum: ['RUN', 'WALK'],
      default: 'RUN',
      index: true,
    },
    steps: {
      type: Number,
      default: 0,
      min: 0,
    },
    localDate: {
      type: String,
      required: true,
      match: /^\d{4}-\d{2}-\d{2}$/,
      index: true,
    },
    startedAt: {
      type: Date,
      required: true,
    },
    endedAt: {
      type: Date,
      required: true,
    },
    durationSeconds: {
      type: Number,
      required: true,
      min: 0,
    },
    movingSeconds: {
      type: Number,
      required: true,
      min: 0,
    },
    distanceMeters: {
      type: Number,
      required: true,
      min: 0,
    },
    avgPaceSecondsPerKm: {
      type: Number,
      default: 0,
      min: 0,
    },
    bestPaceSecondsPerKm: {
      type: Number,
      default: 0,
      min: 0,
    },
    caloriesBurned: {
      type: Number,
      default: 0,
      min: 0,
    },
    elevationGainMeters: {
      type: Number,
      default: 0,
      min: 0,
    },
    maxElevationMeters: {
      type: Number,
      default: 0,
    },
    ignoredVehicleSeconds: {
      type: Number,
      default: 0,
      min: 0,
    },
    splits: {
      type: [runSplitSchema],
      default: [],
    },
    routePoints: {
      type: [routePointSchema],
      default: [],
    },
  },
  {
    timestamps: true,
  }
);

runSchema.index({ userId: 1, clientRunId: 1 }, { unique: true });
runSchema.index({ userId: 1, localDate: -1, startedAt: -1 });

export const Run = mongoose.model('Run', runSchema);
