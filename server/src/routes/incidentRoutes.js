import { Router } from 'express';
import { requireAuth } from '../middleware/requireAuth.js';
import { optionalAuth } from '../middleware/optionalAuth.js';
import { requireRoles } from '../middleware/requireRoles.js';
import { validate } from '../middleware/validate.js';
import { INCIDENT_OFFICIAL_ROLES } from '../constants/incidents.js';
import { ROLES } from '../constants/roles.js';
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
  postLivePublishToken,
  getLiveViewToken,
  getActiveLiveIncidents,
  removeIncident,
  restoreIncident,
} from '../controllers/incidentController.js';

const listIncidentsQueryWithViewSchema = listIncidentsQuerySchema.merge(listViewQuerySchema);
const listEventsQueryWithViewSchema = listEventsQuerySchema.merge(listViewQuerySchema);

const router = Router();

router.get(
  '/',
  optionalAuth,
  validate(listIncidentsQueryWithViewSchema, 'query'),
  getIncidents,
);

router.post('/', optionalAuth, validate(createIncidentSchema), postIncident);

router.get(
  '/live/active',
  requireAuth,
  requireRoles(...INCIDENT_OFFICIAL_ROLES),
  getActiveLiveIncidents,
);

router.post(
  '/:id/live/token',
  optionalAuth,
  validate(incidentIdParamSchema, 'params'),
  postLivePublishToken,
);

router.get(
  '/:id/live/token',
  requireAuth,
  requireRoles(...INCIDENT_OFFICIAL_ROLES, ROLES.RESPONDER),
  validate(incidentIdParamSchema, 'params'),
  getLiveViewToken,
);

router.get(
  '/:id',
  optionalAuth,
  validate(incidentIdParamSchema, 'params'),
  getIncident,
);

router.get(
  '/:id/events',
  optionalAuth,
  validate(incidentIdParamSchema, 'params'),
  validate(listEventsQueryWithViewSchema, 'query'),
  getEvents,
);

router.patch(
  '/:id/status',
  requireAuth,
  validate(incidentIdParamSchema, 'params'),
  validate(updateIncidentStatusSchema),
  patchIncidentStatus,
);

router.delete(
  '/:id',
  requireAuth,
  requireRoles(...SYSTEM_ADMIN_ROLES),
  validate(incidentIdParamSchema, 'params'),
  removeIncident,
);

router.post(
  '/:id/restore',
  requireAuth,
  requireRoles(...SYSTEM_ADMIN_ROLES),
  validate(incidentIdParamSchema, 'params'),
  restoreIncident,
);

export default router;
