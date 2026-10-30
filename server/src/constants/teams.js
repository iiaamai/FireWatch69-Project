export const TEAM_AVAILABILITY = Object.freeze({
  AVAILABLE: 'available',
  ASSIGNED: 'assigned',
  UNAVAILABLE: 'unavailable',
});

export const TEAM_AVAILABILITY_VALUES = Object.freeze(Object.values(TEAM_AVAILABILITY));

export const ASSIGNMENT_STATUS = Object.freeze({
  ASSIGNED: 'assigned',
  ACCEPTED: 'accepted',
  EN_ROUTE: 'en_route',
  ON_SCENE: 'on_scene',
  COMPLETED: 'completed',
  CANCELLED: 'cancelled',
});

export const ASSIGNMENT_STATUS_VALUES = Object.freeze(Object.values(ASSIGNMENT_STATUS));

export const TEAM_OFFICIAL_ROLES = Object.freeze(['system_admin', 'barangay_official']);
