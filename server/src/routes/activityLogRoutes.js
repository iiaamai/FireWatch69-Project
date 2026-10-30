import { Router } from 'express';
import { requireAuth } from '../middleware/requireAuth.js';
import { requireRoles } from '../middleware/requireRoles.js';
import { validate } from '../middleware/validate.js';
import { SYSTEM_ADMIN_ROLES } from '../constants/roles.js';
import { listActivityLogsQuerySchema, createActivityLogSchema } from '../validators/activityLogValidators.js';
import { listViewQuerySchema } from '../validators/archiveValidators.js';
import { getActivityLogs, postActivityLog } from '../controllers/activityLogController.js';

const listActivityLogsQueryWithViewSchema = listActivityLogsQuerySchema.merge(listViewQuerySchema);

const router = Router();

router.use(requireAuth, requireRoles(...SYSTEM_ADMIN_ROLES));

router.get('/', validate(listActivityLogsQueryWithViewSchema, 'query'), getActivityLogs);
router.post('/', validate(createActivityLogSchema), postActivityLog);

export default router;
