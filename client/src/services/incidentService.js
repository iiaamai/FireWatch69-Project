import { apiFetch, buildQuery } from './httpClient.js';
import { mapApiIncidentToUi, apiSeverityFromUi } from '../utils/incidentApiMap.js';
import { mapApiIncidentToHistoryRow } from '../utils/historyApiMap.js';
import { mapPositionToLngLat } from '../data/seed/geo.js';
import { TABLE_PAGE_SIZE } from '../constants/pagination.js';

export async function fetchIncidentsPage(params = {}, options) {
  const body = await apiFetch(`/incidents${buildQuery({ limit: TABLE_PAGE_SIZE, ...params })}`, options);
  return {
    incidents: body.data.incidents.map((row) => mapApiIncidentToUi(row)),
    meta: body.meta,
  };
}

export async function fetchHistoryIncidentsPage(params = {}) {
  const body = await apiFetch(
    `/incidents${buildQuery({
      limit: TABLE_PAGE_SIZE,
      ...params,
    })}`,
  );
  return {
    history: body.data.incidents.map((row) => mapApiIncidentToHistoryRow(row)),
    meta: body.meta,
  };
}

export async function archiveIncidentApi(id) {
  await apiFetch(`/incidents/${id}`, { method: 'DELETE' });
}

export async function restoreIncidentApi(id) {
  const body = await apiFetch(`/incidents/${id}/restore`, { method: 'POST' });
  return mapApiIncidentToHistoryRow(body.data.incident);
}

export async function fetchIncidentById(id) {
  const body = await apiFetch(`/incidents/${id}`);
  return body.data.incident;
}

export async function fetchLiveViewToken(id) {
  const body = await apiFetch(`/incidents/${id}/live/token`, { showLoading: false, cache: 'no-store' });
  return body.data;
}

export async function fetchActiveLiveIncidents() {
  const body = await apiFetch('/incidents/live/active', { showLoading: false });
  return body.data.incidents;
}

export async function fetchIncidentEvents(id, params = {}) {
  const body = await apiFetch(`/incidents/${id}/events${buildQuery(params)}`);
  return {
    events: body.data.events,
    meta: body.meta,
  };
}

export async function patchIncidentStatus(id, payload) {
  const body = await apiFetch(`/incidents/${id}/status`, {
    method: 'PATCH',
    body: JSON.stringify(payload),
  });
  return body.data.incident;
}

export async function loadIncidentWithTimeline(id) {
  const [apiIncident, eventsResult] = await Promise.all([
    fetchIncidentById(id),
    fetchIncidentEvents(id, { page: 1, limit: 50 }),
  ]);
  return mapApiIncidentToUi(apiIncident, eventsResult.events);
}

const HISTORY_STATUS_TO_API = {
  resolved: 'closed',
  contained: 'contained',
  false_alarm: 'rejected',
};

export async function createStaffEncodedIncidentApi(item, assignedTeamId) {
  const [lng, lat] = mapPositionToLngLat(item.position);
  const reportedAt = item.date.includes('T') && !item.date.endsWith('Z')
    ? new Date(item.date.length === 16 ? `${item.date}:00` : item.date).toISOString()
    : new Date(item.date).toISOString();
  const body = await apiFetch('/incidents', {
    method: 'POST',
    body: JSON.stringify({
      reportSource: 'staff_encoded',
      incidentType: item.cause || 'Fire incident',
      description: item.cause || `Staff-encoded record at ${item.location}`,
      severity: apiSeverityFromUi(item.severity),
      status: HISTORY_STATUS_TO_API[item.finalStatus] ?? 'closed',
      location: { type: 'Point', coordinates: [lng, lat] },
      addressText: item.location,
      reportedAt,
      assignedTeamId: assignedTeamId ?? undefined,
      responseTimeMinutes: item.responseTimeMin,
      resolutionTimeMinutes: item.resolutionTimeMin,
    }),
  });
  return {
    row: mapApiIncidentToHistoryRow(body.data.incident),
    incidentId: body.data.incident.id,
  };
}
