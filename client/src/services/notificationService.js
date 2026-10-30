import { apiFetch, buildQuery } from './httpClient.js';
import { mapApiNotificationToUi } from '../utils/notificationApiMap.js';
import { TABLE_PAGE_SIZE } from '../constants/pagination.js';

export async function fetchNotificationsPage(params = {}) {
  const body = await apiFetch(`/notifications${buildQuery({ limit: TABLE_PAGE_SIZE, ...params })}`);
  return {
    notifications: body.data.notifications.map((row) => mapApiNotificationToUi(row)),
    meta: body.meta,
  };
}

export async function markNotificationReadApi(id) {
  const body = await apiFetch(`/notifications/${id}/read`, { method: 'PATCH' });
  return mapApiNotificationToUi(body.data.notification);
}

export async function markAllNotificationsReadApi() {
  await apiFetch('/notifications/read-all', { method: 'PATCH' });
}

export async function postNotificationApi(payload) {
  const body = await apiFetch('/notifications', {
    method: 'POST',
    body: JSON.stringify({
      type: payload.type,
      title: payload.title,
      message: payload.message,
      severity: payload.severity,
      incidentId: payload.incidentId ?? null,
    }),
  });
  return mapApiNotificationToUi(body.data.notification);
}
