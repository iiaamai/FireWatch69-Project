export const EVACUATION_AVAILABILITY = Object.freeze({
  AVAILABLE: 'available',
  LIMITED: 'limited',
  FULL: 'full',
  CLOSED: 'closed',
  UNKNOWN: 'unknown',
});

export const EVACUATION_AVAILABILITY_VALUES = Object.freeze(Object.values(EVACUATION_AVAILABILITY));

export const EVACUATION_OFFICIAL_ROLES = Object.freeze(['system_admin', 'barangay_official']);
