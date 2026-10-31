import { ROLES } from './roles.js';
import { INCIDENT_STATUS } from './incidents.js';
import { EVACUATION_OFFICIAL_ROLES } from './evacuation.js';
import { INCIDENT_OFFICIAL_ROLES } from './incidents.js';
import { TEAM_OFFICIAL_ROLES } from './teams.js';

export const MOBILE_INCIDENT_LIST_SCOPES = Object.freeze(['public', 'mine']);

/** Active pipeline for resident “nearby alerts” (excludes closed + rejected). */
export const PUBLIC_ACTIVE_INCIDENT_STATUSES = Object.freeze(
  Object.values(INCIDENT_STATUS).filter(
    (s) => s !== INCIDENT_STATUS.CLOSED && s !== INCIDENT_STATUS.REJECTED,
  ),
);

export const MOBILE_EVACUATION_READ_ROLES = Object.freeze([
  ...EVACUATION_OFFICIAL_ROLES,
  ROLES.REGISTERED_RESIDENT,
  ROLES.RESPONDER,
]);

export function isIncidentOfficial(role) {
  return INCIDENT_OFFICIAL_ROLES.includes(role);
}

export function isTeamOfficial(role) {
  return TEAM_OFFICIAL_ROLES.includes(role);
}

export function isRegisteredResident(role) {
  return role === ROLES.REGISTERED_RESIDENT;
}

export function isResponder(role) {
  return role === ROLES.RESPONDER;
}

/** Responder-allowed incident status updates (assigned incidents). */
export const RESPONDER_INCIDENT_STATUS_VALUES = Object.freeze([
  INCIDENT_STATUS.RESPONDING,
  INCIDENT_STATUS.ON_SCENE,
  INCIDENT_STATUS.CONTAINED,
  INCIDENT_STATUS.RESOLVED,
]);
