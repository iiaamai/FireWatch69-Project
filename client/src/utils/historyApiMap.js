import { lngLatToMapPosition } from '../data/seed/geo.js';
import { uiSeverityFromApi, INCIDENT_STATUS_TO_UI } from './incidentApiMap.js';
import { incidentStatusMeta } from './status.js';

export function mapApiIncidentToHistoryRow(api) {
  let finalStatus = 'resolved';
  if (api.status === 'rejected') finalStatus = 'false_alarm';
  else if (api.status === 'contained') finalStatus = 'contained';
  else if (!['closed', 'resolved', 'rejected', 'contained'].includes(api.status)) {
    finalStatus = INCIDENT_STATUS_TO_UI[api.status] ?? api.status;
  }

  const uiStage = INCIDENT_STATUS_TO_UI[api.status] ?? api.status;
  const statusLabel =
    api.status === 'rejected'
      ? 'False alarm'
      : incidentStatusMeta[uiStage]?.label ?? api.status.replace(/_/g, ' ');

  return {
    id: api.incidentCode,
    recordId: api.id,
    date: api.reportedAt,
    location: api.addressText || api.landmark || '—',
    severity: uiSeverityFromApi(api.severity),
    responseTimeMin: api.responseTimeMinutes ?? null,
    teamName: api.teamName ?? '—',
    resolutionTimeMin: api.resolutionTimeMinutes ?? null,
    finalStatus,
    statusLabel,
    apiStatus: api.status,
    position: lngLatToMapPosition(api.location.coordinates),
    verifiedMedia: Array.isArray(api.media) ? api.media.length : 0,
    cause: api.incidentType ?? '',
    archived: api.recordStatus === 'archived',
  };
}
