import mongoose from 'mongoose';
import { AiUsage } from '../models/AiUsage.js';
import { RefreshToken } from '../models/RefreshToken.js';
import { env } from './env.js';
import { logger } from '../utils/logger.js';

const globalCache = (globalThis.__evolioMongoose ??= {
  promise: null,
  uri: null,
  indexesEnsured: false,
});

export async function connectDatabase(uri = env.MONGODB_URI) {
  if (!uri) {
    throw new Error('MONGODB_URI is required to connect to MongoDB.');
  }

  if (mongoose.connection.readyState === 1 && globalCache.uri === uri) {
    return mongoose.connection;
  }

  if (globalCache.promise && globalCache.uri === uri) {
    return globalCache.promise;
  }

  mongoose.set('strictQuery', true);
  globalCache.uri = uri;
  globalCache.promise = mongoose
    .connect(uri, {
      autoIndex: env.NODE_ENV !== 'production',
      serverSelectionTimeoutMS: 8000,
      connectTimeoutMS: 5000,
      socketTimeoutMS: 20000,
      maxPoolSize: 10,
      minPoolSize: 1,
    })
    .then(() => {
      if (
        env.NODE_ENV !== 'test' &&
        mongoose.connection.readyState === 1 &&
        !globalCache.indexesEnsured
      ) {
        globalCache.indexesEnsured = true;
        void Promise.all([
          AiUsage.createIndexes().catch(() => {}),
          RefreshToken.createIndexes().catch(() => {}),
        ]);
      }
      logger.info('MongoDB connected', { host: mongoose.connection.host });
      return mongoose.connection;
    })
    .catch((err) => {
      globalCache.promise = null;
      throw err;
    });

  return globalCache.promise;
}

export async function disconnectDatabase() {
  globalCache.promise = null;
  globalCache.uri = null;
  if (mongoose.connection.readyState !== 0) {
    await mongoose.disconnect();
    logger.info('MongoDB disconnected');
  }
}
