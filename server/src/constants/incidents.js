// Proposed enums — validate with stakeholders (docs/model/incident.txt, lifecycle.txt).

export const INCIDENT_SEVERITY = Object.freeze({
  LOW: 'low',
  MEDIUM: 'medium',
  HIGH: 'high',
  CRITICAL: 'critical',
});

export const INCIDENT_SEVERITY_VALUES = Object.freeze(Object.values(INCIDENT_SEVERITY));

export const INCIDENT_STATUS = Object.freeze({
  SUBMITTED: 'submitted',
  UNDER_REVIEW: 'under_review',
  VERIFIED: 'verified',
  DISPATCHED: 'dispatched',
  RESPONDING: 'responding',
  ON_SCENE: 'on_scene',
  CONTAINED: 'contained',
  RESOLVED: 'resolved',
  CLOSED: 'closed',
  REJECTED: 'rejected',
});

export const INCIDENT_STATUS_VALUES = Object.freeze(Object.values(INCIDENT_STATUS));

export const REPORT_SOURCE = Object.freeze({
  RESIDENT_APP: 'resident_app',
  GUEST_APP: 'guest_app',
  STAFF_ENCODED: 'staff_encoded',
  PHONE: 'phone',
  WALK_IN: 'walk_in',
  OTHER: 'other',
});

export const REPORT_SOURCE_VALUES = Object.freeze(Object.values(REPORT_SOURCE));

export const INCIDENT_EVENT_TYPE = Object.freeze({
  SUBMITTED: 'submitted',
  STATUS_CHANGED: 'status_changed',
  SEVERITY_CHANGED: 'severity_changed',
  VERIFIED: 'verified',
  ASSIGNED: 'assigned',
  NOTE_ADDED: 'note_added',
  RESOLVED: 'resolved',
  REOPENED: 'reopened',
  REJECTED: 'rejected',
});

export const INCIDENT_EVENT_TYPE_VALUES = Object.freeze(Object.values(INCIDENT_EVENT_TYPE));

/** Roles with full incident queue access (docs/permissions_matrix.txt — barangay web). */
export const INCIDENT_OFFICIAL_ROLES = Object.freeze(['system_admin', 'barangay_official']);
