import { getClientEnv } from '../config/env.js';
import { mockLoginResponse, mockMeResponse } from '../mocks/authFixtures.js';
import { apiFetch } from './httpClient.js';
import { getStoredToken, setStoredToken } from './tokenStorage.js';

export { getStoredToken, setStoredToken } from './tokenStorage.js';

export async function login(email, password) {
  const { useMock } = getClientEnv();

  if (useMock) {
    await delay(400);
    const body = mockLoginResponse(email, password);
    setStoredToken(body.data.accessToken);
    return body.data;
  }

  const body = await apiFetch('/auth/login', {
    method: 'POST',
    body: JSON.stringify({ email, password }),
  });
  setStoredToken(body.data.accessToken);
  return body.data;
}

export async function fetchMe() {
  const { useMock } = getClientEnv();
  const token = getStoredToken();

  if (!token) {
    throw new Error('Not authenticated');
  }

  if (useMock) {
    await delay(200);
    return mockMeResponse().data.user;
  }

  try {
    const body = await apiFetch('/auth/me');
    return body.data.user;
  } catch (err) {
    setStoredToken(null);
    throw err;
  }
}

export function logout() {
  setStoredToken(null);
}

function delay(ms) {
  return new Promise((resolve) => {
    setTimeout(resolve, ms);
  });
}
