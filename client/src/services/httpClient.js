import { getClientEnv } from '../config/env.js';
import { getStoredToken } from './tokenStorage.js';
import { beginApiLoading, endApiLoading } from './apiLoading.js';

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
      const message = body.message || `Request failed (${res.status})`;
      const err = new Error(message);
      err.status = res.status;
      err.details = body.details;
      throw err;
    }
    return body;
  } catch (err) {
    if (err.name === 'AbortError') {
      throw new Error('Request timed out. Check that the API is running.');
    }
    throw err;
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
