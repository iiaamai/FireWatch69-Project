import { z } from 'zod';
import {
  INCIDENT_SEVERITY_VALUES,
  INCIDENT_STATUS_VALUES,
  REPORT_SOURCE_VALUES,
} from '../constants/incidents.js';

const geoPointSchema = z.object({
  type: z.literal('Point'),
  coordinates: z.tuple([z.number(), z.number()]),
});

const reporterGuestSchema = z.object({
  name: z.string().trim().min(1),
  phone: z.string().trim().optional(),
  label: z.string().trim().optional(),
});

const impactSchema = z.object({
  structuresAffected: z.number().int().min(0).optional(),
  familiesAffected: z.number().int().min(0).optional(),
});

export const listIncidentsQuerySchema = z.object({
  page: z.string().optional(),
  limit: z.string().optional(),
  status: z.enum(INCIDENT_STATUS_VALUES).optional(),
  statuses: z.string().trim().optional(),
  severity: z.enum(INCIDENT_SEVERITY_VALUES).optional(),
  search: z.string().trim().optional(),
  from: z.string().trim().optional(),
  to: z.string().trim().optional(),
  teamId: z.string().trim().optional(),
  scope: z.enum(['public', 'mine']).optional(),
});

export const listEventsQuerySchema = z.object({
  page: z.string().optional(),
  limit: z.string().optional(),
});

export const createIncidentSchema = z.object({
  incidentCode: z.string().trim().min(1).optional(),
  reportSource: z.enum(REPORT_SOURCE_VALUES),
  reportedBy: z.string().trim().optional().nullable(),
  incidentType: z.string().trim().min(1),
  description: z.string().trim().min(1),
  severity: z.enum(INCIDENT_SEVERITY_VALUES),
  status: z.enum(INCIDENT_STATUS_VALUES).optional(),
  location: geoPointSchema,
  addressText: z.string().trim().optional(),
  landmark: z.string().trim().optional(),
  peopleAffectedCount: z.number().int().min(0).optional(),
  impact: impactSchema.optional(),
  reporterGuest: reporterGuestSchema.optional().nullable(),
  reportedAt: z.string().datetime().optional(),
  dispatchFailed: z.boolean().optional(),
  assignedTeamId: z.string().trim().optional(),
  responseTimeMinutes: z.number().int().min(1).optional(),
  resolutionTimeMinutes: z.number().int().min(1).optional(),
  resolvedAt: z.string().datetime().optional(),
});

export const updateIncidentStatusSchema = z.object({
  status: z.enum(INCIDENT_STATUS_VALUES),
  note: z.string().trim().optional(),
  rejectionReason: z.string().trim().optional(),
});

export const incidentIdParamSchema = z.object({
  id: z.string().trim().min(1),
});
