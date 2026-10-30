import { apiFetch, buildQuery } from './httpClient.js';
import { mapApiActivityLogToUiRow } from '../utils/activityLogApiMap.js';
import { TABLE_PAGE_SIZE } from '../constants/pagination.js';

export async function fetchActivityLogsPage(params = {}) {
  const body = await apiFetch(`/activity-logs${buildQuery({ limit: TABLE_PAGE_SIZE, ...params })}`);
  return {
    logs: body.data.logs.map((row) => mapApiActivityLogToUiRow(row)),
    meta: body.meta,
  };
}

export async function postActivityLogApi(payload) {
  const body = await apiFetch('/activity-logs', {
    method: 'POST',
    body: JSON.stringify(payload),
  });
  return mapApiActivityLogToUiRow(body.data.log);
}
