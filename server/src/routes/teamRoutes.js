import { Router } from 'express';
import { requireAuth } from '../middleware/requireAuth.js';
import { requireRoles } from '../middleware/requireRoles.js';
import { validate } from '../middleware/validate.js';
import { TEAM_OFFICIAL_ROLES } from '../constants/teams.js';
import { SYSTEM_ADMIN_ROLES } from '../constants/roles.js';
import { listViewQuerySchema } from '../validators/archiveValidators.js';
import {
  assignTeamSchema,
  createTeamSchema,
  listAssignmentsQuerySchema,
  listTeamsQuerySchema,
  teamIdParamSchema,
  updateTeamSchema,
} from '../validators/teamValidators.js';
import { incidentIdParamSchema } from '../validators/incidentValidators.js';
import {
  getAssignments,
  getTeam,
  getTeams,
  patchTeam,
  deleteTeam,
  postAssignTeam,
  postTeam,
  restoreTeam,
} from '../controllers/teamController.js';

const listTeamsQueryWithViewSchema = listTeamsQuerySchema.merge(listViewQuerySchema);

const router = Router();

router.use(requireAuth, requireRoles(TEAM_OFFICIAL_ROLES));

router.get('/', validate(listTeamsQueryWithViewSchema, 'query'), getTeams);
router.post('/', validate(createTeamSchema), postTeam);
router.get('/assignments/list', validate(listAssignmentsQuerySchema.merge(listViewQuerySchema), 'query'), getAssignments);
router.get('/:id', validate(teamIdParamSchema, 'params'), getTeam);
router.patch('/:id', validate(teamIdParamSchema, 'params'), validate(updateTeamSchema), patchTeam);
router.delete('/:id', validate(teamIdParamSchema, 'params'), deleteTeam);
router.post(
  '/:id/restore',
  requireRoles(...SYSTEM_ADMIN_ROLES),
  validate(teamIdParamSchema, 'params'),
  restoreTeam,
);

export const assignRouter = Router();
assignRouter.use(requireAuth, requireRoles(TEAM_OFFICIAL_ROLES));
assignRouter.post(
  '/:id/assign',
  validate(incidentIdParamSchema, 'params'),
  validate(assignTeamSchema),
  postAssignTeam
);

export default router;
