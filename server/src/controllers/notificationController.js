import { asyncHandler } from '../utils/asyncHandler.js';
import {
  createNotificationForUser,
  listNotificationsForUser,
  markAllNotificationsRead,
  markNotificationRead,
} from '../services/notificationService.js';

export const getNotifications = asyncHandler(async (req, res) => {
  const result = await listNotificationsForUser(req.query, req.user._id.toString());
  res.json({ data: { notifications: result.notifications }, meta: result.meta });
});

export const patchNotificationRead = asyncHandler(async (req, res) => {
  const notification = await markNotificationRead(req.params.id, req.user._id.toString());
  res.json({ data: { notification } });
});

export const postNotificationsReadAll = asyncHandler(async (req, res) => {
  const result = await markAllNotificationsRead(req.user._id.toString());
  res.json({ data: result });
});

export const postNotification = asyncHandler(async (req, res) => {
  const notification = await createNotificationForUser(req.body, req.user._id);
  res.status(201).json({ data: { notification } });
});
