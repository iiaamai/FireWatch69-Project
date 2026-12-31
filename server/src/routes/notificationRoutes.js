import { Router } from 'express';
import { requireAuth } from '../middleware/requireAuth.js';
import { validate } from '../middleware/validate.js';
import {
  listNotificationsQuerySchema,
  notificationIdParamSchema,
  createNotificationSchema,
} from '../validators/notificationValidators.js';
import {
  getNotifications,
  patchNotificationRead,
  postNotification,
  postNotificationsReadAll,
} from '../controllers/notificationController.js';
import { listViewQuerySchema } from '../validators/archiveValidators.js';
import { z } from 'zod';
import { registerPushTarget, unregisterPushTarget } from '../services/pushService.js';
import { asyncHandler } from '../utils/asyncHandler.js';

const listNotificationsQueryWithViewSchema = listNotificationsQuerySchema.merge(listViewQuerySchema);

const router = Router();

router.use(requireAuth);

const pushTargetSchema = z.object({ token: z.string().min(20).max(4096), platform: z.enum(['resident_android', 'responder_android', 'web']) });
router.post('/push-target', validate(pushTargetSchema), asyncHandler(async (req, res) => {
  await registerPushTarget(req.user._id, req.body.token, req.body.platform);
  res.status(204).end();
}));
router.delete('/push-target', validate(z.object({ token: z.string().min(20).max(4096) })), asyncHandler(async (req, res) => {
  await unregisterPushTarget(req.user._id, req.body.token);
  res.status(204).end();
}));
router.post('/push-target/remove', validate(z.object({ token: z.string().min(20).max(4096) })), asyncHandler(async (req, res) => {
  await unregisterPushTarget(req.user._id, req.body.token);
  res.status(204).end();
}));

router.get('/', validate(listNotificationsQueryWithViewSchema, 'query'), getNotifications);
router.post('/', validate(createNotificationSchema), postNotification);
router.patch('/read-all', postNotificationsReadAll);
router.patch(
  '/:id/read',
  validate(notificationIdParamSchema, 'params'),
  patchNotificationRead,
);

export default router;
