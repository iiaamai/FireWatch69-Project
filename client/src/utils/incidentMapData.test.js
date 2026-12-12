import test from 'node:test';
import assert from 'node:assert/strict';
import {
  collectActiveMapIncidents, incidentMapCoordinates, isActiveMapIncident,
  normalizeMapCoordinates, toHeatCollection, toIncidentMapPoint,
} from './incidentMapData.js';

test('keeps valid original longitude/latitude and rejects malformed locations', () => {
  assert.deepEqual(normalizeMapCoordinates([120.981, 14.59]), [120.981, 14.59]);
  for (const invalid of [null, [14.59, 120.98], ['120.98', 14.59], [Infinity, 0], []]) {
    assert.equal(normalizeMapCoordinates(invalid), null);
  }
  assert.equal(incidentMapCoordinates({ position: { x: 250, y: 100 } }), null);
  assert.equal(incidentMapCoordinates({ position: { x: 250, y: 100 } }, true).length, 2);
});

test('active maps exclude resolved, closed, rejected and unknown statuses', () => {
  for (const status of ['reported', 'under_review', 'verified', 'dispatched', 'responding', 'on_scene', 'contained']) {
    assert.equal(isActiveMapIncident({ status }), true, status);
  }
  for (const status of ['resolved', 'closed', 'rejected', 'unknown', null]) {
    assert.equal(isActiveMapIncident({ status }), false, status);
  }
});

test('loads all pages of authorized active incidents without duplicate pins', async () => {
  const calls = [];
  const result = await collectActiveMapIncidents(async (params, options) => {
    calls.push(params.page);
    assert.equal(options.cache, 'no-store');
    assert.match(params.statuses, /verified/);
    return { meta: { totalPages: 2 }, incidents: params.page === 1
      ? [{ id: '1', status: 'verified' }, { id: 'closed', status: 'resolved' }]
      : [{ id: '1', status: 'dispatched' }, { id: '2', status: 'contained' }] };
  });
  assert.deepEqual(calls, [1, 2]);
  assert.deepEqual(result, [{ id: '1', status: 'dispatched' }, { id: '2', status: 'contained' }]);
});

test('only active incidents are marked for the emergency pulse', () => {
  const point = { id: 'incident-1', coordinates: [121.2, 14.59] };
  assert.equal(toIncidentMapPoint({ ...point, status: 'verified' }).active, true);
  assert.equal(toIncidentMapPoint({ ...point, status: 'resolved' }).active, false);
});

test('heatmap uses pin coordinates without incident or reporter identifiers', () => {
  const point = toIncidentMapPoint({
    id: 'incident-1', incidentCode: 'FW-1', coordinates: [121.2, 14.59],
    reporter: { name: 'private', phone: 'private' },
  });
  assert.deepEqual(toHeatCollection([point]), {
    type: 'FeatureCollection',
    features: [{ type: 'Feature', properties: {}, geometry: { type: 'Point', coordinates: [121.2, 14.59] } }],
  });
});
