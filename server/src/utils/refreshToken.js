import crypto from 'crypto';
import { getEnv } from '../config/env.js';
import { AppError } from './AppError.js';
import { RefreshToken } from '../models/RefreshToken.js';

function hashToken(raw) {
  return crypto.createHash('sha256').update(raw).digest('hex');
}

export function parseJwtDurationMs(duration) {
  const match = /^(\d+)([smhd])$/.exec(String(duration).trim());
  if (!match) {
    return 7 * 24 * 60 * 60 * 1000;
  }
  const n = Number(match[1]);
  const unit = match[2];
  const multipliers = { s: 1000, m: 60_000, h: 3_600_000, d: 86_400_000 };
  return n * multipliers[unit];
}

export async function issueRefreshToken(userId) {
  const { jwtRefreshExpiresIn } = getEnv();
  const raw = crypto.randomBytes(32).toString('base64url');
  const tokenHash = hashToken(raw);
  const expiresAt = new Date(Date.now() + parseJwtDurationMs(jwtRefreshExpiresIn));

  await RefreshToken.create({
    userId,
    tokenHash,
    expiresAt,
  });

  return raw;
}

export async function rotateRefreshToken(rawToken) {
  if (!rawToken || typeof rawToken !== 'string') {
    throw new AppError('Invalid or expired session', 401);
  }

  const tokenHash = hashToken(rawToken);
  const existing = await RefreshToken.findOne({ tokenHash });
  if (!existing || existing.revokedAt || existing.expiresAt <= new Date()) {
    if (existing && !existing.revokedAt) {
      existing.revokedAt = new Date();
      await existing.save();
    }
    throw new AppError('Invalid or expired session', 401);
  }

  const { jwtRefreshExpiresIn } = getEnv();
  const newRaw = crypto.randomBytes(32).toString('base64url');
  const newHash = hashToken(newRaw);
  const expiresAt = new Date(Date.now() + parseJwtDurationMs(jwtRefreshExpiresIn));

  const next = await RefreshToken.create({
    userId: existing.userId,
    tokenHash: newHash,
    expiresAt,
  });

  existing.revokedAt = new Date();
  existing.replacedBy = next._id;
  await existing.save();

  return { rawToken: newRaw, userId: existing.userId };
}

export async function revokeRefreshToken(rawToken) {
  if (!rawToken) return;
  const tokenHash = hashToken(rawToken);
  const existing = await RefreshToken.findOne({ tokenHash });
  if (existing && !existing.revokedAt) {
    existing.revokedAt = new Date();
    await existing.save();
  }
}

export async function revokeRefreshFromRequest(req) {
  const { refreshCookieName } = getEnv();
  const cookieValue = req.cookies?.[refreshCookieName];
  const bodyToken = req.body?.refreshToken;
  const presented = cookieValue || bodyToken;
  await revokeRefreshToken(presented);
}