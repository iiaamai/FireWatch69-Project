import { z } from 'zod';

export const listActivityLogsQuerySchema = z.object({
  page: z.string().optional(),
  limit: z.string().optional(),
  search: z.string().trim().optional(),
  user: z.string().trim().optional(),
  module: z.string().trim().optional(),
  action: z.string().trim().optional(),
  date: z.string().trim().optional(),
});

export const createActivityLogSchema = z.object({
  action: z.string().trim().min(1),
  module: z.string().trim().min(1),
  description: z.string().trim().min(1),
  incidentId: z.string().trim().optional().nullable(),
  entityId: z.string().trim().optional().nullable(),
});
