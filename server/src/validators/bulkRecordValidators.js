import { z } from 'zod';

export const bulkRecordSchema = z.object({
  entity: z.enum(['incidents', 'teams', 'centers', 'users']),
  action: z.enum(['archive', 'purge']),
  ids: z.array(z.string().regex(/^[a-f\d]{24}$/i)).min(1).max(50)
    .refine((ids) => new Set(ids).size === ids.length, 'Duplicate IDs are not allowed'),
});
