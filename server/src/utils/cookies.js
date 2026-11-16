import { getEnv } from '../config/env.js';
import { parseJwtDurationMs } from './refreshToken.js';

export function setRefreshCookie(res, rawToken) {
  const { refreshCookieName, jwtRefreshExpiresIn, isProd } = getEnv();
  const maxAgeMs = parseJwtDurationMs(jwtRefreshExpiresIn);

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