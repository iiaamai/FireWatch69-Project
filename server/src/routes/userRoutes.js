import { Router } from 'express';
import {
  createUser,
  getUsers,
  patchMe,
  patchUser,
  patchUserStatus,
  removeUser,
  restoreUser,
} from '../controllers/userController.js';
import { validate } from '../middleware/validate.js';
import { requireAuth } from '../middleware/requireAuth.js';
import { requireRoles } from '../middleware/requireRoles.js';
import {
  createUserSchema,
  listUsersQuerySchema,
  patchMeSchema,
  patchUserStatusSchema,
  updateUserSchema,
  userIdParamSchema,
} from '../validators/userValidators.js';
import { ROLES } from '../constants/roles.js';
import { SYSTEM_ADMIN_ROLES } from '../constants/roles.js';
import { listViewQuerySchema } from '../validators/archiveValidators.js';

const listUsersQueryWithViewSchema = listUsersQuerySchema.merge(listViewQuerySchema);
const profileRoles = [
  ROLES.SYSTEM_ADMIN,
  ROLES.BARANGAY_OFFICIAL,
  ROLES.RESPONDER,
  ROLES.REGISTERED_RESIDENT,
];

const router = Router();

router.patch('/me', requireAuth, requireRoles(...profileRoles), validate(patchMeSchema), patchMe);

router.use(requireAuth, requireRoles(...SYSTEM_ADMIN_ROLES));

router.post('/', validate(createUserSchema), createUser);
router.get('/', validate(listUsersQueryWithViewSchema, 'query'), getUsers);
router.patch('/:id', validate(userIdParamSchema, 'params'), validate(updateUserSchema), patchUser);
router.patch(
  '/:id/status',
  validate(userIdParamSchema, 'params'),
  validate(patchUserStatusSchema),
  patchUserStatus,
);
router.delete('/:id', validate(userIdParamSchema, 'params'), removeUser);
router.post('/:id/restore', validate(userIdParamSchema, 'params'), restoreUser);

export default router;
