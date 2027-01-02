import { z } from 'zod';

export const responderLocationSchema = z.object({
  incidentId: z.string().regex(/^[a-f\d]{24}$/i),
  assignmentId: z.string().regex(/^[a-f\d]{24}$/i),
  coordinates: z.tuple([
    z.number().finite().min(-180).max(180),
    z.number().finite().min(-90).max(90),
  ]),
  accuracyMeters: z.number().finite().min(0).max(100),
  capturedAt: z.string().datetime({ offset: true }),
  uploadStartedAt: z.string().datetime({ offset: true }).optional(),
  fixId: z.string().min(1).max(100).optional(),
  ageMs: z.number().int().min(0).max(5000).optional(),
  speedMps: z.number().finite().min(0).max(75).optional(),
  courseDegrees: z.number().finite().min(0).lt(360).optional(),
});

export const trackingIncidentParamsSchema = z.object({ incidentId: z.string().regex(/^[a-f\d]{24}$/i) });

export const responderRouteSchema = z.object({
  incidentId: z.string().regex(/^[a-f\d]{24}$/i),
  assignmentId: z.string().regex(/^[a-f\d]{24}$/i),
  coordinates: z.array(z.tuple([z.number().finite().min(-180).max(180), z.number().finite().min(-90).max(90)])).min(2).max(2000),
  distanceMeters: z.number().finite().min(0).max(1000000),
  durationSeconds: z.number().finite().min(0).max(86400),
  originCapturedAt: z.string().datetime({ offset: true }).optional(),
  routeId: z.string().min(1).max(100).optional(),
});
