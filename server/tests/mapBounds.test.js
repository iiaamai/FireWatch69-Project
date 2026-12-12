import test from 'node:test';
import assert from 'node:assert/strict';
import { parseMapBounds, pointWithinMapBounds } from '../src/config/mapBounds.js';

const polygon = JSON.stringify({ type: 'Polygon', coordinates: [[[120, 14], [121, 14], [120, 15], [120, 14]]] });

test('off or invalid map bounds do not reject SOS coordinates', () => {
  assert.equal(parseMapBounds('false', polygon), null);
  assert.equal(parseMapBounds('true', ''), null);
  assert.equal(parseMapBounds('true', '{"type":"Polygon","coordinates":[[[120,14],[121,14],[120,15],[121,15]]]}'), null);
  assert.equal(pointWithinMapBounds([122, 16], null), true);
});

test('SOS validation uses the polygon, not the camera rectangle', () => {
  const bounds = parseMapBounds('true', polygon);
  assert.deepEqual(bounds?.cameraBounds, [[120, 14], [121, 15]]);
  assert.equal(pointWithinMapBounds([120.2, 14.3], bounds), true);
  assert.equal(pointWithinMapBounds([120.5, 14.5], bounds), true);
  assert.equal(pointWithinMapBounds([120.8, 14.8], bounds), false);
});
