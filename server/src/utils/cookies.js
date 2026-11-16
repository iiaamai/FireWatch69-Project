import { getEnv } from '../config/env.js';

export function setRefreshCookie(res, rawToken) {
  const { refreshCookieName, jwtRefreshExpiresIn, isProd } = getEnv();
  const maxAgeMs = (() => {
    const match = /^(\d+)([smhd])$/.exec(String(jwtRefreshExpiresIn).trim());
    if (!match) return 7 * 24 * 60 * 60 * 1000;
    const n = Number(match[1]);
    const unit = match[2];
    const multipliers = { s: 1000, m: 60_000, h: 3_600_000, d: 86_400_000 };
    return n * multipliers[unit];
  })();

  res.cookie(refreshCookieName, rawToken, {
    httpOnly: true,
    secure: isProd,
    sameSite: isProd ? 'none' : 'lax',
    maxAge: maxAgeMs,
    path: '/api/auth',
  });
}

export function clearRefreshCookie(res) {
  const { refreshCookieName, isProd } = getEnv();
  res.clearCookie(refreshCookieName, {
    httpOnly: true,
    secure: isProd,
    sameSite: isProd ? 'none' : 'lax',
    path: '/api/auth',
  });
}