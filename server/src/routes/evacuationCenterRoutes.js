import { Router } from 'express';
import { requireAuth } from '../middleware/requireAuth.js';
import { requireRoles } from '../middleware/requireRoles.js';
import { validate } from '../middleware/validate.js';
import { EVACUATION_OFFICIAL_ROLES } from '../constants/evacuation.js';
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

router.use(requireAuth, requireRoles(...EVACUATION_OFFICIAL_ROLES));

router.get('/', validate(listEvacuationCentersQueryWithViewSchema, 'query'), getEvacuationCenters);
router.post('/', validate(createEvacuationCenterSchema), postEvacuationCenter);
router.patch(
  '/:id',
  validate(evacuationCenterIdParamSchema, 'params'),
  validate(patchEvacuationCenterSchema),
  patchEvacuationCenter,
);
router.delete(
  '/:id',
  validate(evacuationCenterIdParamSchema, 'params'),
  deleteEvacuationCenter,
);
router.post(
  '/:id/restore',
  requireRoles(...SYSTEM_ADMIN_ROLES),
  validate(evacuationCenterIdParamSchema, 'params'),
  restoreEvacuationCenter,
);

export default router;
