import { Incident } from '../models/Incident.js';
import { enrichIncidentsPublicJson } from './incidentEnrichment.js';
import { RECORD_STATUS } from '../constants/archive.js';

function parseRange(query) {
  const filter = { recordStatus: { $ne: RECORD_STATUS.ARCHIVED } };
  if (query.from) {
    const fromDate = new Date(query.from);
    if (!Number.isNaN(fromDate.getTime())) {
      filter.reportedAt = { ...(filter.reportedAt ?? {}), $gte: fromDate };
    }
  }
  if (query.to) {
    const toDate = new Date(`${query.to}T23:59:59.999Z`);
    if (!Number.isNaN(toDate.getTime())) {
      filter.reportedAt = { ...(filter.reportedAt ?? {}), $lte: toDate };
    }
  }
  return filter;
}

function average(nums) {
  const values = nums.filter((n) => typeof n === 'number' && !Number.isNaN(n));
  if (!values.length) return 0;
  return values.reduce((a, b) => a + b, 0) / values.length;
}

export async function getAnalyticsSummary(query) {
  const filter = parseRange(query);
  const rows = await Incident.find(filter).sort({ reportedAt: -1 }).limit(500);
  const incidents = await enrichIncidentsPublicJson(rows);

  const records = incidents.map((row) => ({
    id: row.id,
    incidentCode: row.incidentCode,
    date: row.reportedAt,
    location: row.addressText || row.landmark || '—',
    severity: row.severity === 'medium' ? 'moderate' : row.severity,
    responseTimeMin: row.responseTimeMinutes ?? null,
    resolutionTimeMin: row.resolutionTimeMinutes ?? null,
    teamName: row.teamName ?? 'Unassigned',
    verifiedMedia: Array.isArray(row.media) ? row.media.length : 0,
    status: row.status,
    coordinates: row.location?.coordinates ?? null,
  }));

  const locationCounts = new Map();
  records.forEach((r) => {
    const key = r.location;
    const prev = locationCounts.get(key) ?? { location: key, count: 0, coordinates: r.coordinates };
    prev.count += 1;
    locationCounts.set(key, prev);
  });
  const hotspots = [...locationCounts.values()].sort((a, b) => b.count - a.count);

  const topLocation = hotspots[0]?.location ?? null;

  return {
    summary: {
      totalIncidents: records.length,
      criticalIncidents: records.filter((r) => r.severity === 'critical').length,
      avgResponseTimeMin: Number(average(records.map((r) => r.responseTimeMin)).toFixed(1)),
      avgResolutionTimeMin: Math.round(average(records.map((r) => r.resolutionTimeMin))),
      topLocation,
    },
    records,
    hotspots,
  };
}
