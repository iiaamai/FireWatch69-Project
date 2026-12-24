import { lngLatToMapPosition } from '../data/seed/geo.js';
import { normalizeMapCoordinates } from './incidentMapData.js';

const REPORT_SOURCE_LABELS = {
  resident_app: 'Resident',
  guest_app: 'Guest',
  staff_encoded: 'Staff encoded',
  phone: 'Hotline',
  walk_in: 'Walk-in',
  other: 'Other',
};

export const INCIDENT_STATUS_TO_UI = {
  submitted: 'reported',
  under_review: 'reported',
  verified: 'verified',
  dispatched: 'dispatched',
  responding: 'responding',
  on_scene: 'on_scene',
  contained: 'contained',
  resolved: 'resolved',
  closed: 'resolved',
  rejected: 'resolved',
};

export const UI_STATUS_TO_API = {
  reported: 'submitted',
  verified: 'verified',
  dispatched: 'dispatched',
  responding: 'responding',
  on_scene: 'on_scene',
  contained: 'contained',
  resolved: 'resolved',
};

/** API list filter for UI status chips (may map to multiple API statuses). */
export const UI_STATUS_TO_API_STATUSES = {
  reported: 'submitted,under_review',
  verified: 'verified',
  dispatched: 'dispatched',
  responding: 'responding',
  on_scene: 'on_scene',
  contained: 'contained',
  resolved: 'resolved,closed',
};

export function uiSeverityFromApi(severity) {
  return severity === 'medium' ? 'moderate' : severity;
}

export function apiSeverityFromUi(severity) {
  return severity === 'moderate' ? 'medium' : severity;
}

const REPORTER_ROLE_LABELS = {
  system_admin: 'System admin',
  barangay_official: 'Barangay official',
  responder: 'Responder',
  registered_resident: 'Registered resident',
};

function buildReporter(apiIncident) {
  const user = apiIncident.reportedByUser;
  if (user?.fullName) {
    return {
      name: user.fullName,
      phone: user.phoneNumber || '—',
      type: REPORTER_ROLE_LABELS[user.role] ?? REPORT_SOURCE_LABELS[apiIncident.reportSource] ?? 'Reporter',
    };
  }
  if (apiIncident.reporterGuest) {
    return {
      name: apiIncident.reporterGuest.name,
      phone: apiIncident.reporterGuest.phone ?? '—',
      type: apiIncident.reporterGuest.label ?? 'Reporter',
    };
  }
  return {
    name: 'Unknown reporter',
    phone: '—',
    type: REPORT_SOURCE_LABELS[apiIncident.reportSource] ?? 'Other',
  };
}

function eventsToTimeline(events) {
  return events
    .slice()
    .sort((a, b) => new Date(a.occurredAt) - new Date(b.occurredAt))
    .map((e) => ({
      id: e.id,
      time: e.occurredAt,
      label: e.note ?? e.eventType.replace(/_/g, ' '),
      actor: e.actorId ? 'Staff' : 'System',
    }));
}

export function mapApiIncidentToUi(apiIncident, events = []) {
  const status = INCIDENT_STATUS_TO_UI[apiIncident.status] ?? apiIncident.status;
  const coordinates = normalizeMapCoordinates(apiIncident.location?.coordinates);
  return {
    id: apiIncident.id,
    incidentCode: apiIncident.incidentCode,
    reportSource: apiIncident.reportSource,
    reportedBy: apiIncident.reportedBy,
    incidentType: apiIncident.incidentType,
    description: apiIncident.description,
    severity: uiSeverityFromApi(apiIncident.severity),
    status,
    location: apiIncident.addressText ?? '',
    landmark: apiIncident.landmark ?? '',
    coordinates,
    position: coordinates ? lngLatToMapPosition(coordinates) : { x: 0, y: 0 },
    addressText: apiIncident.addressText ?? '',
    peopleAffectedCount: apiIncident.peopleAffectedCount ?? 0,
    structuresAffected: apiIncident.impact?.structuresAffected ?? 0,
    familiesAffected: apiIncident.impact?.familiesAffected ?? 0,
    assignedTeamId: apiIncident.assignedTeamId ?? null,
    assignedTeamIds: apiIncident.assignedTeamIds ?? (apiIncident.assignedTeamId ? [apiIncident.assignedTeamId] : []),
    assignments: apiIncident.assignments ?? [],
    currentAssignment: apiIncident.currentAssignment,
    dispatchFailed: Boolean(apiIncident.dispatchFailed),
    reportedAt: apiIncident.reportedAt,
    lastUpdate: apiIncident.updatedAt,
    resolvedAt: apiIncident.resolvedAt,
    responseTimeMin: apiIncident.responseTimeMinutes ?? null,
    reporter: buildReporter(apiIncident),
    media: [],
    timeline: eventsToTimeline(events),
  };
}

export function mapUiStatusToApi(uiStatus) {
  return UI_STATUS_TO_API[uiStatus] ?? uiStatus;
}
