import { Router } from 'express';
import { requireAuth } from '../middleware/requireAuth.js';
import { requireRoles } from '../middleware/requireRoles.js';
import { validate } from '../middleware/validate.js';
import { INCIDENT_OFFICIAL_ROLES } from '../constants/incidents.js';
import { SYSTEM_ADMIN_ROLES } from '../constants/roles.js';
import { listViewQuerySchema } from '../validators/archiveValidators.js';
import {
  createIncidentSchema,
  incidentIdParamSchema,
  listEventsQuerySchema,
  listIncidentsQuerySchema,
  updateIncidentStatusSchema,
} from '../validators/incidentValidators.js';
import {
  getEvents,
  getIncident,
  getIncidents,
  patchIncidentStatus,
  postIncident,
  removeIncident,
  restoreIncident,
} from '../controllers/incidentController.js';

const listIncidentsQueryWithViewSchema = listIncidentsQuerySchema.merge(listViewQuerySchema);
const listEventsQueryWithViewSchema = listEventsQuerySchema.merge(listViewQuerySchema);

const router = Router();

router.use(requireAuth, requireRoles(INCIDENT_OFFICIAL_ROLES));

router.get('/', validate(listIncidentsQueryWithViewSchema, 'query'), getIncidents);
router.post('/', validate(createIncidentSchema), postIncident);
router.get('/:id', validate(incidentIdParamSchema, 'params'), getIncident);
router.get(
  '/:id/events',
  validate(incidentIdParamSchema, 'params'),
  validate(listEventsQueryWithViewSchema, 'query'),
  getEvents
);
router.patch(
  '/:id/status',
  validate(incidentIdParamSchema, 'params'),
  validate(updateIncidentStatusSchema),
  patchIncidentStatus
);
router.delete(
  '/:id',
  requireRoles(...SYSTEM_ADMIN_ROLES),
  validate(incidentIdParamSchema, 'params'),
  removeIncident,
);
router.post(
  '/:id/restore',
  requireRoles(...SYSTEM_ADMIN_ROLES),
  validate(incidentIdParamSchema, 'params'),
  restoreIncident,
);

export default router;
