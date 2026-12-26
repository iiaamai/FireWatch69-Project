import { z } from 'zod';

export const responderLocationSchema = z.object({
  incidentId: z.string().regex(/^[a-f\d]{24}$/i),
  assignmentId: z.string().regex(/^[a-f\d]{24}$/i),
  coordinates: z.tuple([
    z.number().finite().min(-180).max(180),
    z.number().finite().min(-90).max(90),
  ]),
  accuracyMeters: z.number().finite().min(0).max(10000),
  capturedAt: z.string().datetime({ offset: true }),
});

export const trackingIncidentParamsSchema = z.object({ incidentId: z.string().regex(/^[a-f\d]{24}$/i) });
