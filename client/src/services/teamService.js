import { apiFetch, buildQuery } from './httpClient.js';
import { mapApiTeamToUi } from '../utils/teamApiMap.js';
import { mapApiIncidentToUi } from '../utils/incidentApiMap.js';
import { TABLE_PAGE_SIZE } from '../constants/pagination.js';

export async function fetchTeamsPage(params = {}) {
  const body = await apiFetch(`/teams${buildQuery({ limit: TABLE_PAGE_SIZE, ...params })}`);
  return {
    teams: body.data.teams.map((row) => mapApiTeamToUi(row)),
    meta: body.meta,
  };
}

export async function createTeamApi(payload) {
  const body = await apiFetch('/teams', {
    method: 'POST',
    body: JSON.stringify(payload),
  });
  return mapApiTeamToUi({ ...body.data.team, activeAssignment: null });
}

export async function updateTeamApi(id, payload) {
  const body = await apiFetch(`/teams/${id}`, {
    method: 'PATCH',
    body: JSON.stringify(payload),
  });
  return mapApiTeamToUi({ ...body.data.team, activeAssignment: body.data.activeAssignment });
}

export async function assignTeamToIncidentApi(incidentId, teamId) {
  const body = await apiFetch(`/incidents/${incidentId}/assign`, {
    method: 'POST',
    body: JSON.stringify({ teamId }),
  });
  return {
    incident: mapApiIncidentToUi(body.data.incident),
    team: mapApiTeamToUi({ ...body.data.team, activeAssignment: body.data.assignment }),
    assignment: body.data.assignment,
  };
}

export async function deleteTeamApi(id) {
  await apiFetch(`/teams/${id}`, { method: 'DELETE' });
}

export async function restoreTeamApi(id) {
  const body = await apiFetch(`/teams/${id}/restore`, { method: 'POST' });
  return mapApiTeamToUi({ ...body.data.team, activeAssignment: body.data.activeAssignment });
}
