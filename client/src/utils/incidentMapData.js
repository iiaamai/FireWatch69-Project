import { mapPositionToLngLat } from '../data/seed/geo.js';

// Approximate city-scale framing, never an administrative or operating boundary.
// Center reference: UNGEGN Manila, https://ungegn.un.org/dashboard/cities/details?id=108
export const MANILA_INITIAL_BOUNDS = [[120.945, 14.54], [121.028, 14.64]];

export const ACTIVE_INCIDENT_API_STATUSES = [
  'submitted', 'under_review', 'verified', 'dispatched', 'responding', 'on_scene', 'contained',
].join(',');
const activeStatuses = new Set(['reported', ...ACTIVE_INCIDENT_API_STATUSES.split(',')]);

export function isActiveMapIncident(incident) {
  return activeStatuses.has(incident?.status);
}

export function normalizeMapCoordinates(value) {
  if (!Array.isArray(value) || value.length < 2) return null;
  const [lng, lat] = value;
  return Number.isFinite(lng) && Number.isFinite(lat) && Math.abs(lng) <= 180 && Math.abs(lat) <= 90
    ? [lng, lat]
    : null;
}

export function incidentMapCoordinates(incident, useMockData = false) {
  const actual = normalizeMapCoordinates(incident?.coordinates);
  if (actual || !useMockData) return actual;
  const position = incident?.position;
  if (!Number.isFinite(position?.x) || !Number.isFinite(position?.y)) return null;
  return normalizeMapCoordinates(mapPositionToLngLat(position));
}

export function toIncidentMapPoint(incident, useMockData = false) {
  const coordinates = incidentMapCoordinates(incident, useMockData);
  if (!coordinates || !incident.id) return null;
  const point = { id: incident.id, label: incident.incidentCode || 'Fire incident', severity: incident.severity, coordinates };
  return incident.status == null ? point : { ...point, active: isActiveMapIncident(incident) };
}

export function toHeatCollection(points) {
  return {
    type: 'FeatureCollection',
    features: points.map(({ coordinates }) => ({
      type: 'Feature',
      properties: {},
      geometry: { type: 'Point', coordinates },
    })),
  };
}

export async function collectActiveMapIncidents(fetchPage, signal) {
  const incidents = new Map();
  let page = 1;
  let totalPages;
  do {
    const result = await fetchPage(
      { page, limit: 100, statuses: ACTIVE_INCIDENT_API_STATUSES, view: 'active' },
      { signal, showLoading: false, cache: 'no-store' },
    );
    if (!Number.isSafeInteger(result.meta?.totalPages) || result.meta.totalPages < 0) {
      throw new Error('Invalid incident map pagination.');
    }
    for (const incident of result.incidents) {
      if (isActiveMapIncident(incident)) incidents.set(incident.id, incident);
    }
    totalPages = result.meta.totalPages;
    page += 1;
  } while (page <= totalPages);
  return [...incidents.values()];
}
