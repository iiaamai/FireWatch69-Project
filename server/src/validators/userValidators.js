import { z } from 'zod';
import { ROLE_VALUES, ACCOUNT_STATUS_VALUES } from '../constants/roles.js';
import { passwordPolicySchema } from './passwordPolicy.js';

export const createUserSchema = z.object({
  fullName: z.string().trim().min(1, 'Full name is required'),
  email: z.string().trim().toLowerCase().email(),
  password: passwordPolicySchema,
  role: z.enum(ROLE_VALUES),
  phoneNumber: z.string().trim().optional(),
  homeAddress: z.string().trim().optional(),
  accountStatus: z.enum(ACCOUNT_STATUS_VALUES).optional(),
  departmentOrTeam: z.string().trim().optional(),
});

export const listUsersQuerySchema = z.object({
  page: z.string().optional(),
  limit: z.string().optional(),
  search: z.string().trim().optional(),
  role: z.enum(ROLE_VALUES).optional(),
});

export const userIdParamSchema = z.object({
  id: z.string().trim().min(1),
});

export const updateUserSchema = z
  .object({
    fullName: z.string().trim().min(1).optional(),
    email: z.string().trim().toLowerCase().email().optional(),
    password: passwordPolicySchema.optional(),
    role: z.enum(ROLE_VALUES).optional(),
    phoneNumber: z.string().trim().optional(),
    homeAddress: z.string().trim().optional(),
    accountStatus: z.enum(ACCOUNT_STATUS_VALUES).optional(),
    departmentOrTeam: z.string().trim().optional(),
  })
  .refine((data) => Object.keys(data).length > 0, { message: 'At least one field is required' });

export const patchUserStatusSchema = z.object({
  accountStatus: z.enum(ACCOUNT_STATUS_VALUES),
});

export const patchMeSchema = z
  .object({
    fullName: z.string().trim().min(1).optional(),
    phoneNumber: z.string().trim().optional(),
    homeAddress: z.string().trim().optional(),
    password: passwordPolicySchema.optional(),
  })
  .refine((data) => Object.keys(data).length > 0, { message: 'At least one field is required' });
