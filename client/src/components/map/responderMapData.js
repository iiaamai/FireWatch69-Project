import { normalizeMapCoordinates } from '../../utils/incidentMapData.js';

export const RESPONDER_STALE_MS = 30_000;
const PREFIX = 'responder:';
const remainingLines = new WeakMap();

export function mergeTrackingRow(current, incoming) {
  if (!current) return incoming;
  const time = (value) => Date.parse(value) || 0;
  const newer = Number.isFinite(current.sequence) && Number.isFinite(incoming.sequence)
    ? incoming.sequence >= current.sequence : time(incoming.capturedAt) >= time(current.capturedAt);
  const row = newer
    ? { ...current, ...incoming } : { ...current };
  row.route = time(incoming.route?.updatedAt) > time(current.route?.updatedAt)
    ? incoming.route : current.route;
  if (row.route) {
    for (const update of [current.route, incoming.route, current.routeProgress, incoming.routeProgress]) {
      if (update?.revision === row.route.revision && update?.progress &&
          update.progress.meters > (row.route.progress?.meters ?? -1)) {
        row.route = { ...row.route, progress: update.progress };
      }
    }
  }
  return row;
}

export function remainingResponseLine(route) {
  const line = route?.coordinates;
  if (!Array.isArray(line)) return [];
  if (remainingLines.has(route)) return remainingLines.get(route);
  const { segment, fraction } = route.progress ?? {};
  if (!Number.isInteger(segment) || segment < 0 || segment + 1 >= line.length ||
      !Number.isFinite(fraction) || fraction < 0 || fraction > 1) return line;
  const remaining = [line[segment].map((value, index) => value + (line[segment + 1][index] - value) * fraction), ...line.slice(segment + 1)];
  remainingLines.set(route, remaining);
  return remaining;
}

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
  const captured = Date.parse(location?.freshnessAt ?? location?.capturedAt ?? location?.receivedAt);
  return !Number.isFinite(captured) || now - captured >= RESPONDER_STALE_MS;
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
      if (entry.frame != null) cancelAnimationFrame(entry.frame);
      entry.unmount();
      store.delete(key);
    }
  }
  for (const [key, location] of points) {
    let entry = store.get(key);
    if (!entry) {
      const { element, unmount } = mount();
      const marker = new Marker({ element, anchor: 'bottom' });
      marker.setLngLat(location.coordinates).addTo(map);
      entry = { marker, unmount, point: location.coordinates, target: location.coordinates };
      store.set(key, entry);
      measureRender(location);
    } else if (entry.target[0] !== location.coordinates[0] || entry.target[1] !== location.coordinates[1]) {
      moveMarker(entry, location);
    }
    const element = entry.marker.getElement();
    const name = location.responderName || 'Responder';
    const team = location.teamName || 'Response team';
    const stale = isResponderLocationStale(location, now);
    const label = [name, team, stale ? 'Last known location' : 'Live location',
      Number.isFinite(location.accuracyMeters) ? `accuracy ±${Math.round(location.accuracyMeters)} m` : null,
      Number.isFinite(Date.parse(location.receivedAt)) ? `last updated ${location.receivedAt}` : 'update time unavailable',
    ].filter(Boolean).join(', ');
    element.dataset.stale = String(stale);
    element.title = label;
    element.setAttribute('role', 'img');
    element.setAttribute('aria-label', label);
  }
}

function moveMarker(entry, location) {
  const target = location.coordinates;
  entry.target = target;
  if (entry.frame != null) cancelAnimationFrame(entry.frame);
  const reducedMotion = globalThis.matchMedia?.('(prefers-reduced-motion: reduce)').matches;
  if (reducedMotion || typeof requestAnimationFrame !== 'function') {
    entry.marker.setLngLat(target);
    entry.point = target;
    measureRender(location);
    return;
  }
  const from = entry.point;
  let start;
  const draw = (timestamp) => {
    start ??= timestamp;
    const fraction = Math.min(1, (timestamp - start) / 250);
    entry.point = from.map((value, index) => value + (target[index] - value) * fraction);
    entry.marker.setLngLat(entry.point);
    entry.frame = fraction < 1 ? requestAnimationFrame(draw) : null;
    if (fraction === 1) measureRender(location);
  };
  entry.frame = requestAnimationFrame(draw);
}

function measureRender(location) {
  if (!import.meta.env?.DEV || !globalThis.location ||
      new URLSearchParams(globalThis.location.search).get('trackingStats') !== '1') return;
  const captured = Date.parse(location.capturedAt);
  const upload = Date.parse(location.uploadStartedAt);
  const received = Date.parse(location.receivedAt);
  const rendered = Date.now();
  if (![captured, upload, received].every(Number.isFinite)) return;
  console.debug('Tracking timing (ms)', {
    captureToUpload: upload - captured, uploadToServer: received - upload,
    serverToRender: rendered - received, captureToRender: rendered - captured,
  });
}

export function responderFocusBounds(focus, locations) {
  const points = [focus, ...[...responderPointsByIdentity(locations).values()].map((item) => item.coordinates)];
  const longitudes = points.map(([lng]) => lng);
  const latitudes = points.map(([, lat]) => lat);
  return [[Math.min(...longitudes), Math.min(...latitudes)], [Math.max(...longitudes), Math.max(...latitudes)]];
}
