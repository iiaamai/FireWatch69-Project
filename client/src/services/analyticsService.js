import { apiFetch, buildQuery } from './httpClient.js';
import { lngLatToMapPosition } from '../data/seed/geo.js';

export async function fetchAnalyticsSummary(params = {}) {
  const body = await apiFetch(`/analytics/summary${buildQuery(params)}`);
  const data = body.data;
  const records = (data.records ?? []).map((row) => ({
    id: row.id,
    date: row.date,
    location: row.location,
    severity: row.severity,
    responseTimeMin: row.responseTimeMin,
    resolutionTimeMin: row.resolutionTimeMin,
    teamName: row.teamName,
    verifiedMedia: row.verifiedMedia ?? 0,
    position: row.coordinates ? lngLatToMapPosition(row.coordinates) : { x: 500, y: 325 },
    status: row.status,
  }));
  return {
    summary: data.summary,
    records,
    hotspots: (data.hotspots ?? []).map((h) => ({ name: h.location, value: h.count, location: h.location })),
  };
}
