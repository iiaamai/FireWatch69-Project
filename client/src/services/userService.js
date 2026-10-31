import { apiFetch, buildQuery } from './httpClient.js';
import { mapApiUserToUi } from '../utils/userApiMap.js';
import { TABLE_PAGE_SIZE } from '../constants/pagination.js';

export async function fetchUsersPage(params = {}) {
  const body = await apiFetch(`/users${buildQuery({ limit: TABLE_PAGE_SIZE, ...params })}`);
  return {
    users: body.data.users.map((row) => mapApiUserToUi(row)),
    meta: body.meta,
  };
}

export async function createUserApi(payload) {
  const body = await apiFetch('/users', {
    method: 'POST',
    body: JSON.stringify(payload),
  });
  return mapApiUserToUi(body.data.user);
}

export async function updateUserApi(id, payload) {
  const body = await apiFetch(`/users/${id}`, {
    method: 'PATCH',
    body: JSON.stringify(payload),
  });
  return mapApiUserToUi(body.data.user);
}

export async function patchUserStatusApi(id, accountStatus) {
  const body = await apiFetch(`/users/${id}/status`, {
    method: 'PATCH',
    body: JSON.stringify({ accountStatus }),
  });
  return mapApiUserToUi(body.data.user);
}

export async function deleteUserApi(id) {
  await apiFetch(`/users/${id}`, { method: 'DELETE' });
}

export async function restoreUserApi(id) {
  const body = await apiFetch(`/users/${id}/restore`, { method: 'POST' });
  return mapApiUserToUi(body.data.user);
}

export async function patchMeApi(payload) {
  const body = await apiFetch('/users/me', {
    method: 'PATCH',
    body: JSON.stringify(payload),
  });
  return body.data.user;
}
