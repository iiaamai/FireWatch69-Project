import test from 'node:test';
import assert from 'node:assert/strict';
import { advanceRoute } from '../src/services/routeProgress.js';

const at = new Date('2027-01-02T01:00:00Z');
const route = { coordinates: [[0, 0], [0.001, 0], [0.001, 0.001]], distanceMeters: 240, durationSeconds: 120 };

test('projecting reliable fixes at a turn trims forward and estimates remaining travel', () => {
  const makeFix = (coordinates, courseDegrees) => ({ coordinates, courseDegrees, speedMps: 9, accuracyMeters: 6 });
  const first = advanceRoute(route, makeFix([0.0002, 0], 90), undefined, at);
  assert.equal(first.segment, 0);
  assert.ok(Math.abs(first.remainingDistanceMeters - 216) < 1);
  const next = advanceRoute({ ...route, progress: first }, makeFix([0.001, 0.0001], 0),
    { capturedAt: at, location: { coordinates: [0.0002, 0] } }, new Date(+at + 12000));
  assert.equal(next.segment, 1);
  assert.ok(next.remainingDurationSeconds < first.remainingDurationSeconds);
  const reversed = advanceRoute({ ...route, progress: next }, makeFix([0.001, 0.00002], 180),
    { capturedAt: at, location: { coordinates: [0.001, 0.0001] } }, new Date(+at + 15000));
  assert.equal(reversed, next);
});

test('overlapping parallel segments, weak fixes and stationary drift retain progress', () => {
  const loop = { coordinates: [[0, 0], [0.0004, 0], [0.0004, 0.00005], [0, 0.00005]], distanceMeters: 100, durationSeconds: 50 };
  const fix = { coordinates: [0.0002, 0.000025], accuracyMeters: 12, speedMps: 4 };
  const previous = { capturedAt: new Date(+at - 10000), location: { coordinates: [0, 0] } };
  assert.equal(advanceRoute(loop, fix, previous, at), undefined);
  assert.equal(advanceRoute(loop, { ...fix, accuracyMeters: 60 }, previous, at), undefined);
  assert.equal(advanceRoute(loop, { ...fix, speedMps: 0 }, previous, at), undefined);
  assert.equal(advanceRoute(loop, { ...fix, courseDegrees: 90 }, previous, at).segment, 0);
});
