import { z } from 'zod';

export const listNotificationsQuerySchema = z.object({
  page: z.string().optional(),
  limit: z.string().optional(),
  filter: z.enum(['all', 'unread', 'incidents', 'responders', 'evacuation']).optional(),
});

export const notificationIdParamSchema = z.object({
  id: z.string().trim().min(1),
});

export const createNotificationSchema = z.object({
  type: z.string().trim().min(1),
  title: z.string().trim().min(1),
  message: z.string().trim().min(1),
  severity: z.string().trim().optional(),
  incidentId: z.string().trim().optional().nullable(),
});
