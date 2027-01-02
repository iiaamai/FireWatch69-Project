import assert from 'node:assert/strict';
import test from 'node:test';
import { createElement } from 'react';
import { renderToStaticMarkup } from 'react-dom/server';
import react from '@vitejs/plugin-react';
import { createServer } from 'vite';
import {
  mergeTrackingRow, remainingResponseLine, responderMarkerKey, responderFocusBounds, selectResponderLocations, syncResponderMarkers,
} from '../src/components/map/responderMapData.js';

const now = Date.parse('2026-12-31T10:45:00Z');
const fix = (extra = {}) => ({
  responderId: 'member-a', assignmentId: 'assignment-a', teamId: 'team-a',
  incidentId: 'incident-a', responderName: 'Responder A', teamName: 'Team A',
  receivedAt: new Date(now).toISOString(), coordinates: [120.97, 14.61], ...extra,
});

test('progress trims immutable geometry and a reconnect cannot restore the traveled route', () => {
  const coordinates = [[120, 14], [121, 14], [121, 15]];
  const route = { revision: 'route-a', updatedAt: new Date(now).toISOString(), coordinates };
  const snapshot = fix({ sequence: 4, route });
  const moving = fix({ sequence: 5, routeProgress: { revision: 'route-a',
    progress: { segment: 1, fraction: .25, meters: 25 } } });
  const live = mergeTrackingRow(snapshot, moving);
  assert.deepEqual(remainingResponseLine(live.route), [[121, 14.25], [121, 15]]);
  assert.deepEqual(mergeTrackingRow(live, snapshot).route.progress, live.route.progress);
  assert.equal(route.coordinates, coordinates);
  const replacement = fix({ sequence: 6, route: { ...route, revision: 'route-b', updatedAt: new Date(now + 1).toISOString() } });
  assert.deepEqual(remainingResponseLine(mergeTrackingRow(mergeTrackingRow(live, replacement), moving).route), coordinates);
});

test('a delayed REST snapshot cannot replace a newer position or route', () => {
  const first = fix({ capturedAt: new Date(now).toISOString(), route: { updatedAt: new Date(now).toISOString(), durationSeconds: 120 } });
  const route = { updatedAt: new Date(now + 500).toISOString(), durationSeconds: 200 };
  const moved = fix({ coordinates: [120.971, 14.61], capturedAt: new Date(now + 1000).toISOString() });
  const live = mergeTrackingRow(mergeTrackingRow(first, moved), { ...first, route });
  assert.deepEqual(live.coordinates, moved.coordinates);
  assert.equal(live.route.durationSeconds, 200);
  assert.deepEqual(mergeTrackingRow(live, first), live);
});

function mapFixture() {
  const calls = { mounted: 0, unmounted: 0, added: 0, removed: 0 };
  const map = { routeLayer: { unchanged: true } };
  class Marker {
    constructor({ element, anchor }) { this.element = element; this.anchor = anchor; }
    setLngLat(value) { this.coordinates = value; return this; }
    addTo(value) { assert.equal(value, map); calls.added++; return this; }
    getElement() { return this.element; }
    remove() { calls.removed++; }
  }
  const mount = () => {
    calls.mounted++;
    const element = { dataset: {}, attributes: {}, setAttribute(key, value) { this.attributes[key] = value; } };
    return { element, unmount: () => { calls.unmounted++; } };
  };
  const incident = { marker: { remove() { assert.fail('incident must stay independent'); } }, unmount() { assert.fail('incident must stay independent'); } };
  const store = new Map([['pin:incident-a', incident]]);
  const sync = (rows, clock = now) => syncResponderMarkers(store, map, Marker, mount, rows, clock);
  return { calls, map, store, sync, incident };
}

test('mounts real responder pins, handles multiple assignment identities, and moves the same marker on GPS update', () => {
  const { calls, store, sync } = mapFixture();
  const first = fix();
  const reinforcement = fix({ assignmentId: 'assignment-b', teamId: 'team-b', coordinates: [120.98, 14.62] });
  const otherMember = fix({ responderId: 'member-b', coordinates: [120.99, 14.63] });
  sync([first, reinforcement, otherMember]);
  assert.equal(calls.added, 3);
  assert.equal(calls.mounted, 3);
  assert.equal(store.size, 4);
  const initial = store.get(responderMarkerKey(first)).marker;
  assert.equal(initial.anchor, 'bottom');
  const moved = fix({ coordinates: [120.971, 14.612], receivedAt: new Date(now + 1000).toISOString() });
  sync([moved, reinforcement, otherMember], now + 1000);
  assert.equal(store.get(responderMarkerKey(first)).marker, initial);
  assert.deepEqual(initial.coordinates, moved.coordinates);
  assert.equal(calls.added, 3);
});

test('marks a stale fix, cleans removed or closed records, and preserves incident and route layers', () => {
  const { calls, map, store, sync, incident } = mapFixture();
  const first = fix();
  sync([first], now + 30_000);
  const marker = store.get(responderMarkerKey(first)).marker;
  assert.equal(marker.element.dataset.stale, 'true');
  assert.match(marker.element.attributes['aria-label'], /Last known location/);
  sync([], now + 31_000);
  assert.equal(calls.removed, 1);
  assert.equal(calls.unmounted, 1);
  assert.equal(store.get('pin:incident-a'), incident);
  assert.deepEqual(map.routeLayer, { unchanged: true });
});

test('ignores invalid or unidentified fixes and picks the newest valid duplicate', () => {
  const { calls, store, sync } = mapFixture();
  const newest = fix({ receivedAt: new Date(now + 1000).toISOString(), coordinates: [120.98, 14.62] });
  sync([newest, fix(), fix({ responderId: undefined }), fix({ responderId: 'bad', coordinates: [181, 15] }), fix({ assignmentId: 'extra', coordinates: [120.97, 14.61, 3] })]);
  assert.equal(calls.added, 1);
  assert.deepEqual(store.get(responderMarkerKey(newest)).marker.coordinates, newest.coordinates);
});

test('incident selection includes reinforcements, team selection scopes rows, and closed incident clears them', () => {
  const first = fix();
  const reinforcement = fix({ assignmentId: 'assignment-b', responderId: 'member-b', teamId: 'team-b' });
  const unrelated = fix({ assignmentId: 'assignment-c', incidentId: 'other', teamId: 'team-c' });
  const rows = [first, reinforcement, unrelated];
  assert.deepEqual(selectResponderLocations(rows, [], { incidentId: 'incident-a' }), [first, reinforcement]);
  assert.deepEqual(selectResponderLocations(rows, [], { teamId: 'team-b' }), [reinforcement]);
  assert.deepEqual(selectResponderLocations(rows, [{ id: 'incident-a', status: 'resolved' }]), [unrelated]);
});

test('camera fits selected incident plus all actual responder fixes', () => {
  assert.deepEqual(responderFocusBounds([120.97, 14.61], [
    fix({ coordinates: [120.95, 14.62] }),
    fix({ assignmentId: 'assignment-b', coordinates: [121.01, 14.60] }),
  ]), [[120.95, 14.60], [121.01, 14.62]]);
});

test('renders the actual Lucide MapPin SVG for the responder marker', async () => {
  const server = await createServer({
    configFile: false,
    plugins: [react()],
    server: { middlewareMode: true, hmr: false, ws: false, watch: null },
    appType: 'custom',
  });
  try {
    const { ResponderMarker } = await server.ssrLoadModule('/src/components/map/IncidentMarker.jsx');
    const markup = renderToStaticMarkup(createElement(ResponderMarker));
    assert.match(markup, /<svg[^>]+class="[^"]*lucide-map-pin[^"]*firewatch-responder-pin/);
    assert.match(markup, /<path/);
    assert.match(markup, /<circle/);
  } finally {
    await server.close();
  }
});
