import { AppError } from '../utils/AppError.js';
import { User } from '../models/User.js';
import { hashPassword } from '../utils/password.js';
import { parsePagination, paginationMeta } from '../utils/pagination.js';
import { ROLES, ACCOUNT_STATUS } from '../constants/roles.js';
import { applyUserArchiveListFilter } from '../utils/recordArchive.js';
import { disconnectAccountSockets } from '../sockets/realtime.js';

function buildListFilter(query) {
  const filter = {};
  applyUserArchiveListFilter(filter, query);
  if (query.role) {
    filter.role = query.role;
  }
  const search = typeof query.search === 'string' ? query.search.trim() : '';
  if (search) {
    const escaped = search.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
    const regex = new RegExp(escaped, 'i');
    filter.$or = [{ fullName: regex }, { email: regex }, { departmentOrTeam: regex }];
  }
  return filter;
}

export async function listUsers(query) {
  const { page, limit, skip } = parsePagination(query);
  const filter = buildListFilter(query);
  const [total, rows] = await Promise.all([
    User.countDocuments(filter),
    User.find(filter).sort({ fullName: 1 }).skip(skip).limit(limit),
  ]);
  return {
    users: rows.map((user) => user.toSafeJSON()),
    meta: paginationMeta(page, limit, total),
  };
}

export async function updateUserById(id, payload) {
  const user = await User.findById(id);
  if (!user) throw new AppError('User not found', 404);
  if (user.accountStatus === ACCOUNT_STATUS.ARCHIVED) {
    throw new AppError('Cannot update an archived user. Restore the account first.', 400);
  }

  const {
    password,
    email,
    fullName,
    phoneNumber,
    homeAddress,
    role,
    accountStatus,
    departmentOrTeam,
  } = payload;

  if (email !== undefined) {
    user.email = email.toLowerCase();
  }
  if (fullName !== undefined) user.fullName = fullName;
  if (phoneNumber !== undefined) user.phoneNumber = phoneNumber;
  if (homeAddress !== undefined) user.homeAddress = homeAddress;
  if (role !== undefined) user.role = role;
  if (accountStatus !== undefined) {
    if (accountStatus === ACCOUNT_STATUS.ARCHIVED) {
      throw new AppError('Use DELETE to archive a user', 400);
    }
    user.accountStatus = accountStatus;
  }
  if (departmentOrTeam !== undefined) user.departmentOrTeam = departmentOrTeam;
  if (password) {
    user.passwordHash = await hashPassword(password);
  }

  const accessChanged = user.isModified('role') || user.isModified('accountStatus');
  await user.save();
  if (accessChanged) disconnectAccountSockets(user._id);
  return user.toSafeJSON();
}

export async function archiveUserById(id, actorId) {
  const user = await User.findById(id);
  if (!user) throw new AppError('User not found', 404);
  if (user.accountStatus === ACCOUNT_STATUS.ARCHIVED) {
    throw new AppError('User is already archived', 400);
  }
  if (actorId && user._id.toString() === actorId.toString()) {
    throw new AppError('You cannot archive your own account', 400);
  }
  if (user.role === ROLES.SYSTEM_ADMIN) {
    const adminCount = await User.countDocuments({
      role: ROLES.SYSTEM_ADMIN,
      accountStatus: { $ne: ACCOUNT_STATUS.ARCHIVED },
    });
    if (adminCount <= 1) {
      throw new AppError('Cannot archive the last active system admin', 400);
    }
  }
  user.statusBeforeArchive = user.accountStatus;
  user.accountStatus = ACCOUNT_STATUS.ARCHIVED;
  user.archivedAt = new Date();
  user.archivedBy = actorId ?? null;
  await user.save();
  disconnectAccountSockets(user._id);
  return { id: user._id.toString(), archived: true };
}

export async function restoreUserById(id) {
  const user = await User.findById(id);
  if (!user) throw new AppError('User not found', 404);
  if (user.accountStatus !== ACCOUNT_STATUS.ARCHIVED) {
    throw new AppError('User is not archived', 400);
  }
  user.accountStatus = user.statusBeforeArchive || ACCOUNT_STATUS.ACTIVE;
  user.statusBeforeArchive = null;
  user.archivedAt = null;
  user.archivedBy = null;
  user.archiveReason = null;
  await user.save();
  return user.toSafeJSON();
}

/** @deprecated alias — DELETE archives instead of hard delete */
export async function deleteUserById(id, actorId) {
  return archiveUserById(id, actorId);
}
