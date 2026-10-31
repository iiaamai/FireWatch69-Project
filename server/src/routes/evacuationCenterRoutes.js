import { Router } from 'express';
import { requireAuth } from '../middleware/requireAuth.js';
import { requireRoles } from '../middleware/requireRoles.js';
import { validate } from '../middleware/validate.js';
import { EVACUATION_OFFICIAL_ROLES } from '../constants/evacuation.js';
import { MOBILE_EVACUATION_READ_ROLES } from '../constants/mobileAccess.js';
import { SYSTEM_ADMIN_ROLES } from '../constants/roles.js';
import { listViewQuerySchema } from '../validators/archiveValidators.js';
import {
  evacuationCenterIdParamSchema,
  createEvacuationCenterSchema,
  listEvacuationCentersQuerySchema,
  patchEvacuationCenterSchema,
} from '../validators/evacuationValidators.js';
import {
  deleteEvacuationCenter,
  getEvacuationCenters,
  patchEvacuationCenter,
  postEvacuationCenter,
  restoreEvacuationCenter,
} from '../controllers/evacuationCenterController.js';

const listEvacuationCentersQueryWithViewSchema =
  listEvacuationCentersQuerySchema.merge(listViewQuerySchema);

const router = Router();

router.get(
  '/',
  requireAuth,
  requireRoles(...MOBILE_EVACUATION_READ_ROLES),
  validate(listEvacuationCentersQueryWithViewSchema, 'query'),
  getEvacuationCenters,
);

router.post(
  '/',
  requireAuth,
  requireRoles(...EVACUATION_OFFICIAL_ROLES),
  validate(createEvacuationCenterSchema),
  postEvacuationCenter,
);

router.patch(
  '/:id',
  requireAuth,
  requireRoles(...EVACUATION_OFFICIAL_ROLES),
  validate(evacuationCenterIdParamSchema, 'params'),
  validate(patchEvacuationCenterSchema),
  patchEvacuationCenter,
);

router.delete(
  '/:id',
  requireAuth,
  requireRoles(...EVACUATION_OFFICIAL_ROLES),
  validate(evacuationCenterIdParamSchema, 'params'),
  deleteEvacuationCenter,
);

router.post(
  '/:id/restore',
  requireAuth,
  requireRoles(...SYSTEM_ADMIN_ROLES),
  validate(evacuationCenterIdParamSchema, 'params'),
  restoreEvacuationCenter,
);

export default router;
