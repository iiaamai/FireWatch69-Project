import { z } from 'zod';
import { passwordPolicySchema } from './passwordPolicy.js';

export const loginSchema = z.object({
  email: z.string().trim().toLowerCase().email(),
  password: z.string().min(1, 'Password is required'),
});

export const registerSchema = z.object({
  accountType: z.enum(['registered_resident', 'responder']),
  fullName: z.string().trim().min(1, 'Full name is required'),
  email: z.string().trim().toLowerCase().email(),
  password: passwordPolicySchema,
  phoneNumber: z.string().trim().optional(),
  homeAddress: z.string().trim().optional(),
  departmentOrTeam: z.string().trim().optional(),
});

export const refreshSchema = z.object({
  refreshToken: z.string().min(1).optional(),
});
