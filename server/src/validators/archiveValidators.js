import { z } from 'zod';
import { LIST_VIEW_VALUES } from '../constants/archive.js';

export const listViewQuerySchema = z.object({
  view: z.enum(LIST_VIEW_VALUES).optional(),
});
