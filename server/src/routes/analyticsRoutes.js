import { Router } from 'express';
import { requireAuth } from '../middleware/requireAuth.js';
import { requireRoles } from '../middleware/requireRoles.js';
import { validate } from '../middleware/validate.js';
import { INCIDENT_OFFICIAL_ROLES } from '../constants/incidents.js';
import { analyticsQuerySchema } from '../validators/analyticsValidators.js';
import { getAnalytics } from '../controllers/analyticsController.js';

const router = Router();

router.use(requireAuth, requireRoles(...INCIDENT_OFFICIAL_ROLES));

router.get('/summary', validate(analyticsQuerySchema, 'query'), getAnalytics);

export default router;
