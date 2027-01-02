import { Router } from 'express';
import { requireAuth } from '../middleware/requireAuth.js';
import { requireRoles } from '../middleware/requireRoles.js';
import { validate } from '../middleware/validate.js';
import { TEAM_OFFICIAL_ROLES } from '../constants/teams.js';
import { ROLES } from '../constants/roles.js';
import { SYSTEM_ADMIN_ROLES } from '../constants/roles.js';
import { listViewQuerySchema } from '../validators/archiveValidators.js';
import {
  assignTeamSchema,
  assignmentIdParamSchema,
  createTeamSchema,
  listAssignmentsQuerySchema,
  listTeamsQuerySchema,
  reinforcementRequestSchema,
  teamIdParamSchema,
  updateTeamSchema,
} from '../validators/teamValidators.js';
import { incidentIdParamSchema } from '../validators/incidentValidators.js';
import { asyncHandler } from '../utils/asyncHandler.js';
import { departAssignment } from '../services/incidentService.js';
import {
  getAssignments,
  getTeam,
  getTeamResponders,
  getTeamResponder,
  getTeams,
  patchAssignmentReinforcement,
  patchTeam,
  deleteTeam,
  postAssignTeam,
  postTeam,
  restoreTeam,
} from '../controllers/teamController.js';

const listTeamsQueryWithViewSchema = listTeamsQuerySchema.merge(listViewQuerySchema);
const teamReadRoles = [...TEAM_OFFICIAL_ROLES, ROLES.RESPONDER];
const reinforcementRoles = [...TEAM_OFFICIAL_ROLES, ROLES.RESPONDER];

const router = Router();

router.post('/assignments/:assignmentId/depart', requireAuth, requireRoles(ROLES.RESPONDER),
  validate(assignmentIdParamSchema, 'params'), asyncHandler(async (req, res) => {
    const data = await departAssignment(req.params.assignmentId, req.user);
    res.json({ success: true, data });
  }));

router.get(
  '/assignments/list',
  requireAuth,
  requireRoles(...teamReadRoles),
  validate(listAssignmentsQuerySchema.merge(listViewQuerySchema), 'query'),
  getAssignments,
);

router.patch(
  '/assignments/:assignmentId/reinforcement',
  requireAuth,
  requireRoles(...reinforcementRoles),
  validate(assignmentIdParamSchema, 'params'),
  validate(reinforcementRequestSchema),
  patchAssignmentReinforcement,
);

router.get(
  '/responders/:id',
  requireAuth,
  requireRoles(...TEAM_OFFICIAL_ROLES),
  validate(teamIdParamSchema, 'params'),
  getTeamResponder,
);

router.get(
  '/responders',
  requireAuth,
  requireRoles(...TEAM_OFFICIAL_ROLES),
  getTeamResponders,
);

router.get(
  '/',
  requireAuth,
  requireRoles(...TEAM_OFFICIAL_ROLES),
  validate(listTeamsQueryWithViewSchema, 'query'),
  getTeams,
);

router.post(
  '/',
  requireAuth,
  requireRoles(...TEAM_OFFICIAL_ROLES),
  validate(createTeamSchema),
  postTeam,
);

router.get(
  '/:id',
  requireAuth,
  requireRoles(...teamReadRoles),
  validate(teamIdParamSchema, 'params'),
  getTeam,
);

router.patch(
  '/:id',
  requireAuth,
  requireRoles(...TEAM_OFFICIAL_ROLES),
  validate(teamIdParamSchema, 'params'),
  validate(updateTeamSchema),
  patchTeam,
);

router.delete(
  '/:id',
  requireAuth,
  requireRoles(...TEAM_OFFICIAL_ROLES),
  validate(teamIdParamSchema, 'params'),
  deleteTeam,
);

router.post(
  '/:id/restore',
  requireAuth,
  requireRoles(...SYSTEM_ADMIN_ROLES),
  validate(teamIdParamSchema, 'params'),
  restoreTeam,
);

export const assignRouter = Router();
assignRouter.use(requireAuth, requireRoles(...TEAM_OFFICIAL_ROLES));
assignRouter.post(
  '/:id/assign',
  validate(incidentIdParamSchema, 'params'),
  validate(assignTeamSchema),
  postAssignTeam,
);

export default router;
