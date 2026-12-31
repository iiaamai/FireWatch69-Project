import { normalizeMapCoordinates } from '../../utils/incidentMapData.js';

export const RESPONDER_STALE_MS = 30_000;
const PREFIX = 'responder:';

export function responderMarkerKey(location) {
  const { assignmentId, responderId } = location ?? {};
  if (typeof assignmentId !== 'string' || !assignmentId || typeof responderId !== 'string' || !responderId) return null;
  return PREFIX + JSON.stringify([assignmentId, responderId]);
}

export function responderCoordinates(location) {
  const coordinates = normalizeMapCoordinates(location?.coordinates);
  return location?.coordinates?.length === 2 && coordinates && Math.abs(coordinates[1]) <= 85.051129 ? coordinates : null;
}

export function isResponderLocationStale(location, now) {
  const received = Date.parse(location?.receivedAt);
  return !Number.isFinite(received) || now - received >= RESPONDER_STALE_MS;
}

/** Only server-authorized records are supplied. Remove any known closed incident immediately. */
export function selectResponderLocations(locations, incidents, { teamId, incidentId } = {}) {
  const closed = new Set(incidents.filter((item) => ['resolved', 'closed', 'rejected'].includes(item.status)).map((item) => item.id));
  return locations.filter((location) =>
    Boolean(responderMarkerKey(location) && responderCoordinates(location) && location.incidentId) &&
    !closed.has(location.incidentId) &&
    (!teamId || location.teamId === teamId) &&
    (!incidentId || location.incidentId === incidentId),
  );
}

/** Keep only the newest usable fix for each active assignment/responder identity. */
export function responderPointsByIdentity(locations) {
  const points = new Map();
  for (const location of locations) {
    const key = responderMarkerKey(location);
    const coordinates = responderCoordinates(location);
    if (!key || !coordinates) continue;
    const existing = points.get(key);
    const incomingTime = Date.parse(location.receivedAt);
    const existingTime = Date.parse(existing?.receivedAt);
    if (existing && (!Number.isFinite(incomingTime) || (Number.isFinite(existingTime) && incomingTime <= existingTime))) continue;
    points.set(key, { ...location, coordinates });
  }
  return points;
}

/** Reconcile the responder layer independently of incident and route layers. */
export function syncResponderMarkers(store, map, Marker, mount, locations, now) {
  const points = responderPointsByIdentity(locations);
  for (const [key, entry] of store) {
    if (key.startsWith(PREFIX) && !points.has(key)) {
      entry.marker.remove();
      entry.unmount();
      store.delete(key);
    }
  }
  for (const [key, location] of points) {
    let entry = store.get(key);
    if (!entry) {
      const { element, unmount } = mount();
      const marker = new Marker({ element, anchor: 'center' });
      marker.setLngLat(location.coordinates).addTo(map);
      entry = { marker, unmount };
      store.set(key, entry);
    } else {
      entry.marker.setLngLat(location.coordinates);
    }
    const element = entry.marker.getElement();
    const name = location.responderName || 'Responder';
    const team = location.teamName || 'Response team';
    const stale = isResponderLocationStale(location, now);
    const label = [name, team, stale ? 'Last known location' : 'Live location',
      Number.isFinite(Date.parse(location.receivedAt)) ? `last updated ${location.receivedAt}` : 'update time unavailable',
    ].join(', ');
    element.dataset.stale = String(stale);
    element.title = label;
    element.setAttribute('role', 'img');
    element.setAttribute('aria-label', label);
  }
}

export function responderFocusBounds(focus, locations) {
  const points = [focus, ...[...responderPointsByIdentity(locations).values()].map((item) => item.coordinates)];
  const longitudes = points.map(([lng]) => lng);
  const latitudes = points.map(([, lat]) => lat);
  return [[Math.min(...longitudes), Math.min(...latitudes)], [Math.max(...longitudes), Math.max(...latitudes)]];
}
