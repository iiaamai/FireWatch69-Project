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

const listNotificationsQueryWithViewSchema = listNotificationsQuerySchema.merge(listViewQuerySchema);

const router = Router();

router.use(requireAuth);

router.get('/', validate(listNotificationsQueryWithViewSchema, 'query'), getNotifications);
router.post('/', validate(createNotificationSchema), postNotification);
router.patch('/read-all', postNotificationsReadAll);
router.patch(
  '/:id/read',
  validate(notificationIdParamSchema, 'params'),
  patchNotificationRead,
);

export default router;
