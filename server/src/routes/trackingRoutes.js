import { Router } from 'express';
import { requireAuth } from '../middleware/requireAuth.js';
import { requireRoles } from '../middleware/requireRoles.js';
import { validate } from '../middleware/validate.js';
import { ROLES } from '../constants/roles.js';
import { responderLocationSchema, responderRouteSchema, trackingIncidentParamsSchema } from '../validators/trackingValidators.js';
import { getActiveResponderLocations, getIncidentResponderLocations, getResidentIncidentResponderLocations, postMyResponderLocation, postMyResponderRoute } from '../controllers/trackingController.js';

const router = Router();
router.use(requireAuth);
router.post('/responders/me/location', requireRoles(ROLES.RESPONDER), validate(responderLocationSchema), postMyResponderLocation);
router.post('/responders/me/route', requireRoles(ROLES.RESPONDER), validate(responderRouteSchema), postMyResponderRoute);
router.get('/incidents/:incidentId/responders', requireRoles(ROLES.SYSTEM_ADMIN, ROLES.BARANGAY_OFFICIAL, ROLES.RESPONDER), validate(trackingIncidentParamsSchema, 'params'), getIncidentResponderLocations);
router.get('/active/responders', requireRoles(ROLES.SYSTEM_ADMIN, ROLES.BARANGAY_OFFICIAL), getActiveResponderLocations);
router.get('/residents/me/incidents/:incidentId/responders', requireRoles(ROLES.REGISTERED_RESIDENT), validate(trackingIncidentParamsSchema, 'params'), getResidentIncidentResponderLocations);
export default router;
