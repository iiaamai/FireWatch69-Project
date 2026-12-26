import { Router } from 'express';
import { getHealth, getReady } from '../controllers/healthController.js';
import authRoutes from './authRoutes.js';
import userRoutes from './userRoutes.js';
import incidentRoutes from './incidentRoutes.js';
import teamRoutes, { assignRouter as incidentAssignRouter } from './teamRoutes.js';
import evacuationCenterRoutes from './evacuationCenterRoutes.js';
import activityLogRoutes from './activityLogRoutes.js';
import notificationRoutes from './notificationRoutes.js';
import analyticsRoutes from './analyticsRoutes.js';
import bulkRecordRoutes from './bulkRecordRoutes.js';
import trackingRoutes from './trackingRoutes.js';

const router = Router();

router.get('/health/ready', getReady);
router.get('/health', getHealth);
router.use('/auth', authRoutes);
router.use('/users', userRoutes);
router.use('/incidents', incidentRoutes);
router.use('/incidents', incidentAssignRouter);
router.use('/teams', teamRoutes);
router.use('/evacuation-centers', evacuationCenterRoutes);
router.use('/activity-logs', activityLogRoutes);
router.use('/notifications', notificationRoutes);
router.use('/analytics', analyticsRoutes);
router.use('/bulk-records', bulkRecordRoutes);
router.use('/tracking', trackingRoutes);

export default router;
