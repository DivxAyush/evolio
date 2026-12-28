import { Router } from 'express';
import mongoose from 'mongoose';
import { isCloudinaryConfigured } from '../config/cloudinary.js';
import { isGroqConfigured } from '../config/groq.js';
import { sendSuccess } from '../utils/response.js';
import achievementRoutes from './achievement.routes.js';
import adminRoutes from './admin.routes.js';
import authRoutes from './auth.routes.js';
import dailyRoutes from './daily.routes.js';
import foodRoutes from './food.routes.js';
import groupRoutes from './group.routes.js';
import mediaRoutes from './media.routes.js';
import notificationRoutes from './notification.routes.js';
import nutritionRoutes from './nutrition.routes.js';
import paymentRoutes from './payment.routes.js';
import planRoutes from './plan.routes.js';
import runRoutes from './run.routes.js';
import supportRoutes from './support.routes.js';
import taskRoutes from './task.routes.js';
import userRoutes from './user.routes.js';

const router = Router();

router.get('/health', (_req, res) => {
  const dbReady = mongoose.connection.readyState === 1;
  return sendSuccess(res, {
    message: 'Evolio API is running.',
    data: {
      status: 'ok',
      service: 'evolio-backend',
      database: dbReady ? 'connected' : 'disconnected',
      cloudinaryConfigured: isCloudinaryConfigured(),
      groqConfigured: isGroqConfigured(),
      timestamp: new Date().toISOString(),
    },
  });
});

router.use('/auth', authRoutes);
router.use('/users', userRoutes);
router.use('/plans', planRoutes);
router.use('/tasks', taskRoutes);
router.use('/daily', dailyRoutes);
router.use('/achievements', achievementRoutes);
router.use('/food', foodRoutes);
router.use('/media', mediaRoutes);
router.use('/notifications', notificationRoutes);
router.use('/nutrition', nutritionRoutes);
router.use('/runs', runRoutes);
router.use('/groups', groupRoutes);
router.use('/payments', paymentRoutes);
router.use('/support', supportRoutes);
router.use('/admin', adminRoutes);

export default router;
