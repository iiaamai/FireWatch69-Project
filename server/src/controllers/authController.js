import { asyncHandler } from '../utils/asyncHandler.js';
import { AppError } from '../utils/AppError.js';
import { User } from '../models/User.js';
import { hashPassword, verifyPassword } from '../utils/password.js';
import { signAccessToken } from '../utils/token.js';
import { ACCOUNT_STATUS, ROLES } from '../constants/roles.js';
import { issueRefreshToken, rotateRefreshToken, revokeRefreshFromRequest } from '../utils/refreshToken.js';
import { setRefreshCookie, clearRefreshCookie } from '../utils/cookies.js';
import { getEnv } from '../config/env.js';
import { isWebClient } from '../utils/clientPlatform.js';

async function issueSession(user, req, res) {
  const accessToken = signAccessToken(user);
  const refreshToken = await issueRefreshToken(user._id);
  const payload = {
    accessToken,
    user: user.toSafeJSON(),
  };

  if (isWebClient(req)) {
    setRefreshCookie(res, refreshToken);
    return payload;
  }

  payload.refreshToken = refreshToken;
  return payload;
}

function readRefreshFromRequest(req) {
  const { refreshCookieName } = getEnv();
  return req.cookies?.[refreshCookieName] || req.body?.refreshToken || null;
}

export const login = asyncHandler(async (req, res) => {
  const { email, password } = req.body;

  const user = await User.findOne({ email }).select('+passwordHash');

  const ok = user && (await verifyPassword(password, user.passwordHash));
  if (!ok) {
    throw new AppError('Invalid email or password', 401);
  }

  if (user.accountStatus !== ACCOUNT_STATUS.ACTIVE) {
    throw new AppError('Account is not active', 403);
  }

  const data = await issueSession(user, req, res);
  res.status(200).json({
    success: true,
    data,
  });
});

export const register = asyncHandler(async (req, res) => {
  const { password, accountType, fullName, email, phoneNumber, homeAddress, departmentOrTeam } =
    req.body;

  const role =
    accountType === 'responder' ? ROLES.RESPONDER : ROLES.REGISTERED_RESIDENT;
  const accountStatus =
    role === ROLES.RESPONDER ? ACCOUNT_STATUS.PENDING : ACCOUNT_STATUS.ACTIVE;

  const passwordHash = await hashPassword(password);
  const user = await User.create({
    fullName,
    email,
    passwordHash,
    role,
    accountStatus,
    phoneNumber: phoneNumber || undefined,
    homeAddress: homeAddress || undefined,
    departmentOrTeam: departmentOrTeam || undefined,
  });

  if (accountStatus !== ACCOUNT_STATUS.ACTIVE) {
    return res.status(201).json({
      success: true,
      data: { user: user.toSafeJSON(), requiresActivation: true },
    });
  }

  const data = await issueSession(user, req, res);
  res.status(201).json({
    success: true,
    data: {
      ...data,
      requiresActivation: false,
    },
  });
});

export const refresh = asyncHandler(async (req, res) => {
  const presented = readRefreshFromRequest(req);
  const { rawToken: newRefresh, userId } = await rotateRefreshToken(presented);

  const user = await User.findById(userId);
  if (!user || user.accountStatus !== ACCOUNT_STATUS.ACTIVE) {
    throw new AppError('Invalid or expired session', 401);
  }

  const accessToken = signAccessToken(user);
  const data = { accessToken };

  if (isWebClient(req)) {
    setRefreshCookie(res, newRefresh);
  } else {
    data.refreshToken = newRefresh;
  }

  res.status(200).json({ success: true, data });
});

export const logout = asyncHandler(async (req, res) => {
  await revokeRefreshFromRequest(req);
  clearRefreshCookie(res);
  res.status(200).json({ success: true, data: null });
});

export const me = asyncHandler(async (req, res) => {
  res.status(200).json({
    success: true,
    data: { user: req.user.toSafeJSON() },
  });
});