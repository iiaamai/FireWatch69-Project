import { getClientEnv } from '../config/env.js';
import { webClientHeaders } from './clientHeaders.js';
import { setStoredToken, getStoredToken } from './tokenStorage.js';
import { userFacingError } from '../utils/userFacingError.js';

let refreshInFlight = null;

async function authPost(path, options = {}) {
  const { apiUrl } = getClientEnv();
  const res = await fetch(`${apiUrl}${path}`, {
    method: 'POST',
    credentials: 'include',
    headers: {
      'Content-Type': 'application/json',
      ...webClientHeaders(),
      ...(options.headers ?? {}),
    },
    body: options.body,
  });
  const body = await res.json().catch(() => ({}));
  if (!res.ok) {
    throw userFacingError({
      status: res.status,
      serverMessage: body.message,
      cause: { details: body.details, message: body.message },
    });
  }
  return body;
}

export async function refreshSession() {
  if (refreshInFlight) {
    return refreshInFlight;
  }
  refreshInFlight = (async () => {
    const body = await authPost('/auth/refresh', { body: JSON.stringify({}) });
    setStoredToken(body.data.accessToken);
    return body.data.accessToken;
  })();
  try {
    return await refreshInFlight;
  } finally {
    refreshInFlight = null;
  }
}

export async function logoutSession() {
  try {
    await authPost('/auth/logout', { body: JSON.stringify({}) });
  } catch {
    /* best-effort */
  }
  setStoredToken(null);
}

export function accessTokenExpiresAt(token) {
  if (!token) return null;
  const parts = token.split('.');
  if (parts.length < 2) return null;
  try {
    const payload = JSON.parse(atob(parts[1].replace(/-/g, '+').replace(/_/g, '/')));
    if (typeof payload.exp !== 'number') return null;
    return payload.exp * 1000;
  } catch {
    return null;
  }
}

export function scheduleSilentRefresh(callback) {
  const token = getStoredToken();
  const expMs = accessTokenExpiresAt(token);
  if (!expMs) return () => {};
  const refreshAt = expMs - 5 * 60 * 1000;
  const delay = Math.max(0, refreshAt - Date.now());
  const id = window.setTimeout(async () => {
    try {
      await refreshSession();
      callback?.();
    } catch {
      /* 401 handler will surface on next API call */
    }
  }, delay);
  return () => window.clearTimeout(id);
}