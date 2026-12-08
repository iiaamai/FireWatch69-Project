import { Router } from 'express';
import { requireAuth } from '../middleware/requireAuth.js';
import { requireRoles } from '../middleware/requireRoles.js';
import { validate } from '../middleware/validate.js';
import { SYSTEM_ADMIN_ROLES } from '../constants/roles.js';
import { bulkRecordSchema } from '../validators/bulkRecordValidators.js';
import { postBulkRecords } from '../controllers/bulkRecordController.js';

const router = Router();
router.post('/', requireAuth, requireRoles(...SYSTEM_ADMIN_ROLES), validate(bulkRecordSchema), postBulkRecords);
export default router;
