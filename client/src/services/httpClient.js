import { getClientEnv } from '../config/env.js';
import { getStoredToken } from './tokenStorage.js';
import { beginApiLoading, endApiLoading } from './apiLoading.js';
import { userFacingError } from '../utils/userFacingError.js';

const FETCH_TIMEOUT_MS = 15_000;

export async function apiFetch(path, options = {}) {
  const { apiUrl } = getClientEnv();
  const token = getStoredToken();
  const headers = {
    'Content-Type': 'application/json',
    ...(options.headers ?? {}),
  };
  if (token) {
    headers.Authorization = `Bearer ${token}`;
  }

  const controller = new AbortController();
  const timeoutId = window.setTimeout(() => controller.abort(), FETCH_TIMEOUT_MS);

  beginApiLoading();
  try {
    const res = await fetch(`${apiUrl}${path}`, {
      ...options,
      headers,
      signal: controller.signal,
    });
    const body = await res.json().catch(() => ({}));
    if (!res.ok) {
      const err = userFacingError({
        status: res.status,
        serverMessage: body.message,
        cause: { details: body.details, message: body.message },
      });
      err.details = body.details;
      throw err;
    }
    return body;
  } catch (err) {
    if (err?.isUserFacing) throw err;
    throw userFacingError({ cause: err, status: err?.name === 'AbortError' ? 408 : undefined });
  } finally {
    window.clearTimeout(timeoutId);
    endApiLoading();
  }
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
