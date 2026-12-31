import { z } from 'zod';
import { TEAM_AVAILABILITY_VALUES } from '../constants/teams.js';

const geoPointSchema = z.object({
  type: z.literal('Point'),
  coordinates: z.tuple([z.number(), z.number()]),
});

export const listTeamsQuerySchema = z.object({
  page: z.string().optional(),
  limit: z.string().optional(),
  search: z.string().trim().optional(),
  availability: z.enum(TEAM_AVAILABILITY_VALUES).optional(),
});

export const teamIdParamSchema = z.object({
  id: z.string().trim().min(1),
});

export const createTeamSchema = z.object({
  teamName: z.string().trim().min(1),
  teamCode: z.string().trim().optional(),
  department: z.string().trim().optional(),
  leader: z.string().trim().optional().nullable(),
  members: z.array(z.string().trim()).max(5, 'A team can have at most 5 responders.').optional(),
  availability: z.enum(TEAM_AVAILABILITY_VALUES).optional(),
  stationLocation: geoPointSchema.optional().nullable(),
  contactPhone: z.string().trim().optional(),
  vehicleLabel: z.string().trim().optional(),
});

export const updateTeamSchema = createTeamSchema.partial();

export const assignTeamSchema = z.object({
  teamIds: z.array(z.string().trim().min(1)).min(1).max(20).optional(),
  teamId: z.string().trim().min(1).optional(),
}).refine((value) => value.teamId || value.teamIds?.length, {
  message: 'Select at least one response team.',
});

export const listAssignmentsQuerySchema = z.object({
  page: z.string().optional(),
  limit: z.string().optional(),
  teamId: z.string().trim().optional(),
  incidentId: z.string().trim().optional(),
  status: z.string().trim().optional(),
});

export const assignmentIdParamSchema = z.object({
  assignmentId: z.string().trim().min(1),
});

export const reinforcementRequestSchema = z.object({
  notes: z.string().trim().optional(),
  approve: z.boolean().optional(),
}).refine((value) => value.approve !== undefined || value.notes !== undefined, 'Provide notes or an approval decision');
