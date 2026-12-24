import { getClientEnv } from '../config/env.js';
import { getStoredToken } from './tokenStorage.js';
import { beginApiLoading, endApiLoading } from './apiLoading.js';
import { userFacingError } from '../utils/userFacingError.js';
import { refreshSession } from './authSession.js';
import { emitSessionExpired } from './sessionEvents.js';
import { webClientHeaders } from './clientHeaders.js';

const FETCH_TIMEOUT_MS = 15_000;

const NO_REFRESH_PATHS = ['/auth/login', '/auth/register', '/auth/refresh', '/auth/logout'];

function shouldAttemptRefresh(path) {
  return !NO_REFRESH_PATHS.some((p) => path.startsWith(p));
}

export async function apiFetch(path, options = {}) {
  const { apiUrl } = getClientEnv();
  const skipRefresh = options.skipAuthRefresh === true;
  const method = (options.method ?? 'GET').toUpperCase();
  const showLoading = options.showLoading !== false && ['POST', 'PUT', 'PATCH', 'DELETE'].includes(method);

  async function doFetch() {
    const token = getStoredToken();
    const headers = {
      'Content-Type': 'application/json',
      ...webClientHeaders(),
      ...(options.headers ?? {}),
    };
    if (token) {
      headers.Authorization = `Bearer ${token}`;
    }

    const controller = new AbortController();
    const timeoutId = window.setTimeout(() => controller.abort(), FETCH_TIMEOUT_MS);

    if (showLoading) beginApiLoading();
    try {
      const res = await fetch(`${apiUrl}${path}`, {
        ...options,
        headers,
        credentials: 'include',
        signal: controller.signal,
      });
      const body = await res.json().catch(() => ({}));
      return { res, body };
    } finally {
      window.clearTimeout(timeoutId);
      if (showLoading) endApiLoading();
    }
  }

  let result = await doFetch();
  if (
    !skipRefresh &&
    result.res.status === 401 &&
    shouldAttemptRefresh(path)
  ) {
    try {
      await refreshSession();
      result = await doFetch();
    } catch {
      emitSessionExpired();
      throw userFacingError({ status: 401 });
    }
  }

  const { res, body } = result;
  if (!res.ok) {
    if (!skipRefresh && res.status === 401 && shouldAttemptRefresh(path)) {
      emitSessionExpired();
    }
    const err = userFacingError({
      status: res.status,
      serverMessage: body.message,
      cause: { details: body.details, message: body.message },
    });
    err.details = body.details;
    throw err;
  }
  return body;
}

export function buildQuery(params) {
  const search = new URLSearchParams();
  Object.entries(params).forEach(([key, value]) => {
    if (value === undefined || value === null || value === '') return;
    search.set(key, String(value));
  });
  const qs = search.toString();
  return qs ? `?${qs}` : '';
}
