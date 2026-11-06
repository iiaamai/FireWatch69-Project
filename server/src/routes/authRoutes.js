import { Router } from 'express';
import { login, me, register } from '../controllers/authController.js';
import { validate } from '../middleware/validate.js';
import { requireAuth } from '../middleware/requireAuth.js';
import { loginSchema, registerSchema } from '../validators/authValidators.js';

const router = Router();

router.post('/login', validate(loginSchema), login);
router.post('/register', validate(registerSchema), register);
router.get('/me', requireAuth, me);

export default router;
