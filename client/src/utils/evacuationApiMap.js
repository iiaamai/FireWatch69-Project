import { lngLatToMapPosition, mapPositionToLngLat } from '../data/seed/geo.js';

const CENTER_STATUS_FROM_MODEL = {
  limited: 'near_capacity',
  full: 'full',
};

function centerStatusFromOccupancy(occupants, capacity) {
  if (capacity <= 0) return 'available';
  const ratio = occupants / capacity;
  if (ratio >= 1) return 'full';
  if (ratio >= 0.85) return 'near_capacity';
  return 'available';
}

export function mapApiCenterToUi(center) {
  const occupants = center.currentOccupancy ?? 0;
  const derived =
    center.availabilityStatus === 'limited' || center.availabilityStatus === 'full'
      ? CENTER_STATUS_FROM_MODEL[center.availabilityStatus]
      : center.availabilityStatus === 'closed'
        ? 'unavailable'
        : centerStatusFromOccupancy(occupants, center.capacity ?? 0);

  return {
    id: center.id,
    name: center.centerName,
    address: center.addressText,
    position: lngLatToMapPosition(center.location.coordinates),
    capacity: center.capacity ?? 0,
    occupants,
    status: derived,
    photos: center.photos ?? [],
    lastUpdated: center.lastVerifiedAt,
    contactPerson: center.contactDetails?.name ?? '',
    contactNumber: center.contactDetails?.phone ?? '',
    facilities: center.facilities ?? [],
    availabilityStatus: center.availabilityStatus,
  };
}

export function uiCenterStatusToAvailability(status) {
  const map = {
    available: 'available',
    near_capacity: 'limited',
    full: 'full',
    unavailable: 'closed',
  };
  return map[status] ?? 'unknown';
}

export function mapUiCenterToApiPayload(center, { isCreate } = { isCreate: false }) {
  const [lng, lat] = mapPositionToLngLat(center.position);
  const payload = {
    centerName: center.name,
    addressText: center.address,
    location: { type: 'Point', coordinates: [lng, lat] },
    capacity: center.capacity,
    currentOccupancy: center.occupants ?? 0,
    availabilityStatus: uiCenterStatusToAvailability(center.status),
    contactDetails: {
      name: center.contactPerson ?? '',
      phone: center.contactNumber ?? '',
    },
    facilities: center.facilities ?? [],
    photos: center.photos ?? [],
  };
  if (!isCreate) {
    payload.lastVerifiedAt = center.lastUpdated ?? new Date().toISOString();
  }
  return payload;
}
