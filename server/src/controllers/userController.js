import { asyncHandler } from '../utils/asyncHandler.js';
import { User } from '../models/User.js';
import { hashPassword } from '../utils/password.js';
import { ROLES } from '../constants/roles.js';
import {
  deleteUserById,
  listUsers,
  restoreUserById,
  updateUserById,
} from '../services/userService.js';

export const createUser = asyncHandler(async (req, res) => {
  const { password, ...rest } = req.body;
  const passwordHash = await hashPassword(password);

  const user = await User.create({ ...rest, passwordHash });

  res.status(201).json({
    success: true,
    data: { user: user.toSafeJSON() },
  });
});

export const getUsers = asyncHandler(async (req, res) => {
  const result = await listUsers(req.query);
  res.status(200).json({
    success: true,
    data: { users: result.users },
    meta: result.meta,
  });
});

export const patchUser = asyncHandler(async (req, res) => {
  const user = await updateUserById(req.params.id, req.body);
  res.status(200).json({ success: true, data: { user } });
});

export const patchUserStatus = asyncHandler(async (req, res) => {
  const user = await updateUserById(req.params.id, {
    accountStatus: req.body.accountStatus,
  });
  res.status(200).json({ success: true, data: { user } });
});

export const removeUser = asyncHandler(async (req, res) => {
  const result = await deleteUserById(req.params.id, req.user._id);
  res.status(200).json({ success: true, data: result });
});

export const restoreUser = asyncHandler(async (req, res) => {
  const user = await restoreUserById(req.params.id);
  res.status(200).json({ success: true, data: { user } });
});

export const patchMe = asyncHandler(async (req, res) => {
  const payload = { ...req.body };
  if (req.user.role !== ROLES.REGISTERED_RESIDENT) {
    delete payload.homeAddress;
  }
  const user = await updateUserById(req.user._id.toString(), payload);
  res.status(200).json({ success: true, data: { user } });
});
