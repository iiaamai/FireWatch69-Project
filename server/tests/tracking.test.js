import test, { after, before, beforeEach } from 'node:test';
import assert from 'node:assert/strict';
import request from 'supertest';
import app from '../src/app.js';
import { connectTestDb, clearTestDb, closeTestDb } from './helpers/db.js';
import { createTestUser } from './helpers/factories.js';
import { ROLES } from '../src/constants/roles.js';
import { Team } from '../src/models/Team.js';
import { Incident } from '../src/models/Incident.js';
import { Assignment } from '../src/models/Assignment.js';
import { ResponderLocation } from '../src/models/ResponderLocation.js';

before(async () => connectTestDb());
after(async () => closeTestDb());
beforeEach(async () => clearTestDb());

async function tokenFor(email, role) {
  await createTestUser({ email, password: 'Password123!', role, fullName: email });
  const response = await request(app).post('/api/auth/login').send({ email, password: 'Password123!' });
  return response.body.data.accessToken;
}

test('responder can publish latest assigned location and officials can read it', async () => {
  const responder = await createTestUser({ email: 'tracker@example.com', password: 'Password123!', role: ROLES.RESPONDER, fullName: 'Tracker' });
  const team = await Team.create({ teamName: 'Tracking Team', teamCode: 'TT-1', members: [responder.user._id], leader: responder.user._id });
  const incident = await Incident.create({ incidentCode: 'FW69-TRACK-1', reportSource: 'staff_encoded', incidentType: 'structure_fire', description: 'Tracking test', severity: 'high', status: 'dispatched', location: { type: 'Point', coordinates: [120.97, 14.61] }, reportedAt: new Date() });
  const assignment = await Assignment.create({ incident: incident._id, team: team._id, responders: [responder.user._id], status: 'en_route' });
  const responderLogin = await request(app).post('/api/auth/login').send({ email: 'tracker@example.com', password: 'Password123!' });
  const officialToken = await tokenFor('tracking.official@example.com', ROLES.BARANGAY_OFFICIAL);
  const capturedAt = new Date().toISOString();
  const write = await request(app).post('/api/tracking/responders/me/location').set('Authorization', `Bearer ${responderLogin.body.data.accessToken}`).send({ incidentId: incident._id.toString(), assignmentId: assignment._id.toString(), coordinates: [120.975, 14.615], accuracyMeters: 12, capturedAt });
  assert.equal(write.status, 201);
  const read = await request(app).get('/api/tracking/active/responders').set('Authorization', `Bearer ${officialToken}`);
  assert.equal(read.status, 200);
  assert.deepEqual(read.body.data.locations[0].coordinates, [120.975, 14.615]);
  assert.equal(read.body.data.locations[0].responderName, 'Tracker');
  const routeBody = { incidentId: incident._id.toString(), assignmentId: assignment._id.toString(), coordinates: [[120.975, 14.615], [120.97, 14.61]], distanceMeters: 900, durationSeconds: 180, originCapturedAt: capturedAt, routeId: 'synthetic-route-a' };
  const routeWrite = await request(app).post('/api/tracking/responders/me/route').set('Authorization', `Bearer ${responderLogin.body.data.accessToken}`).send(routeBody);
  assert.equal(routeWrite.status, 200);
  const duplicateRoute = await request(app).post('/api/tracking/responders/me/route').set('Authorization', `Bearer ${responderLogin.body.data.accessToken}`).send(routeBody);
  assert.equal(duplicateRoute.status, 200);
  assert.equal(duplicateRoute.body.data.location.duplicate, true);
  const staleRoute = await request(app).post('/api/tracking/responders/me/route').set('Authorization', `Bearer ${responderLogin.body.data.accessToken}`).send({ ...routeBody, routeId: 'stale-revision' });
  assert.equal(staleRoute.status, 409);
  const wrongDestination = await request(app).post('/api/tracking/responders/me/route').set('Authorization', `Bearer ${responderLogin.body.data.accessToken}`).send({ ...routeBody, routeId: 'wrong-endpoint', coordinates: [[120.975, 14.615], [121.02, 14.65]] });
  assert.equal(wrongDestination.status, 400);
  const routeRead = await request(app).get('/api/tracking/active/responders').set('Authorization', `Bearer ${officialToken}`);
  assert.equal(routeRead.body.data.locations[0].route.durationSeconds, 180);
  const stale = await request(app).post('/api/tracking/responders/me/location').set('Authorization', `Bearer ${responderLogin.body.data.accessToken}`).send({ incidentId: incident._id.toString(), assignmentId: assignment._id.toString(), coordinates: [120.976, 14.616], accuracyMeters: 10, capturedAt: new Date(Date.now() - 1000).toISOString() });
  assert.equal(stale.status, 409);
  const movement = { incidentId: incident._id.toString(), assignmentId: assignment._id.toString(),
    coordinates: [120.9749, 14.6149], accuracyMeters: 7, capturedAt: new Date(Date.parse(capturedAt) + 1800).toISOString(),
    fixId: 'synthetic-followup', speedMps: 6, courseDegrees: 225 };
  const moved = await request(app).post('/api/tracking/responders/me/location').set('Authorization', `Bearer ${responderLogin.body.data.accessToken}`).send(movement);
  assert.equal(moved.status, 201);
  assert.equal(moved.body.data.location.route.revision, routeBody.routeId);
  assert.ok(moved.body.data.location.route.progress.remainingDistanceMeters < routeBody.distanceMeters);
  const lostAckRetry = await request(app).post('/api/tracking/responders/me/location').set('Authorization', `Bearer ${responderLogin.body.data.accessToken}`).send(movement);
  assert.equal(lostAckRetry.body.data.location.duplicate, true);
  assert.equal(lostAckRetry.body.data.location.sequence, moved.body.data.location.sequence);
  const skewed = { ...movement, fixId: 'synthetic-clock-skew', ageMs: 200,
    capturedAt: new Date(Date.now() + 45_000).toISOString() };
  const withSkew = await request(app).post('/api/tracking/responders/me/location').set('Authorization', `Bearer ${responderLogin.body.data.accessToken}`).send(skewed);
  assert.equal(withSkew.status, 201);
  assert.equal(withSkew.body.data.location.capturedAt, skewed.capturedAt);
  assert.ok(Math.abs(Date.parse(withSkew.body.data.location.freshnessAt) - Date.now()) < 2000);
  incident.status = 'closed';
  await incident.save();
  const afterClose = await request(app).post('/api/tracking/responders/me/location').set('Authorization', `Bearer ${responderLogin.body.data.accessToken}`).send({ incidentId: incident._id.toString(), assignmentId: assignment._id.toString(), coordinates: [120.976, 14.616], accuracyMeters: 10, capturedAt: new Date().toISOString() });
  assert.equal(afterClose.status, 409);
  const afterCloseRoute = await request(app).post('/api/tracking/responders/me/route').set('Authorization', `Bearer ${responderLogin.body.data.accessToken}`).send(routeBody);
  assert.equal(afterCloseRoute.status, 409);
});

test('location writes reject invalid coordinates', async () => {
  const token = await tokenFor('outsider@example.com', ROLES.RESPONDER);
  const response = await request(app).post('/api/tracking/responders/me/location').set('Authorization', `Bearer ${token}`).send({ incidentId: '507f1f77bcf86cd799439011', assignmentId: '507f1f77bcf86cd799439012', coordinates: [181, 100], accuracyMeters: 10, capturedAt: new Date().toISOString() });
  assert.equal(response.status, 400);
});

test('responder cannot publish a location for another responder assignment', async () => {
  const outsiderToken = await tokenFor('location.outsider@example.com', ROLES.RESPONDER);
  const assigned = await createTestUser({ email: 'location.assigned@example.com', password: 'Password123!', role: ROLES.RESPONDER, fullName: 'Assigned' });
  const team = await Team.create({ teamName: 'Scoped Team', teamCode: 'ST-1', members: [assigned.user._id], leader: assigned.user._id });
  const incident = await Incident.create({ incidentCode: 'FW69-TRACK-2', reportSource: 'staff_encoded', incidentType: 'structure_fire', description: 'Scope test', severity: 'high', status: 'dispatched', location: { type: 'Point', coordinates: [120.97, 14.61] }, reportedAt: new Date() });
  const assignment = await Assignment.create({ incident: incident._id, team: team._id, responders: [assigned.user._id], status: 'en_route' });
  const response = await request(app).post('/api/tracking/responders/me/location').set('Authorization', `Bearer ${outsiderToken}`).send({ incidentId: incident._id.toString(), assignmentId: assignment._id.toString(), coordinates: [120.975, 14.615], accuracyMeters: 10, capturedAt: new Date().toISOString() });
  assert.equal(response.status, 403);
  const route = await request(app).post('/api/tracking/responders/me/route').set('Authorization', `Bearer ${outsiderToken}`).send({ incidentId: incident._id.toString(), assignmentId: assignment._id.toString(), coordinates: [[120.975, 14.615], [120.97, 14.61]], distanceMeters: 900, durationSeconds: 180 });
  assert.equal(route.status, 403);
});

test('resident cannot read responder locations', async () => {
  const token = await tokenFor('resident.tracking@example.com', ROLES.REGISTERED_RESIDENT);
  const response = await request(app).get('/api/tracking/active/responders').set('Authorization', `Bearer ${token}`);
  assert.equal(response.status, 403);
});

test('resident reads only active responder positions for their own incident, including multiple teams', async () => {
  const owner = await createTestUser({ email: 'tracking.owner@example.com', role: ROLES.REGISTERED_RESIDENT, fullName: 'Report Owner' });
  const otherResident = await createTestUser({ email: 'tracking.other@example.com', role: ROLES.REGISTERED_RESIDENT, fullName: 'Other Owner' });
  const responderA = await createTestUser({ email: 'tracking.a@example.com', role: ROLES.RESPONDER, fullName: 'Responder A' });
  const responderB = await createTestUser({ email: 'tracking.b@example.com', role: ROLES.RESPONDER, fullName: 'Responder B' });
  const ownerToken = (await request(app).post('/api/auth/login').send({ email: 'tracking.owner@example.com', password: 'Password123!' })).body.data.accessToken;
  const otherToken = (await request(app).post('/api/auth/login').send({ email: 'tracking.other@example.com', password: 'Password123!' })).body.data.accessToken;
  const officialToken = await tokenFor('tracking.viewer@example.com', ROLES.BARANGAY_OFFICIAL);
  const guestToken = await tokenFor('tracking.guest@example.com', ROLES.GUEST);
  const incident = await Incident.create({ incidentCode: 'FW69-RES-TRACK-1', reportSource: 'resident_app', reportedBy: owner.user._id, incidentType: 'structure_fire', description: 'Owner scope test', severity: 'high', status: 'dispatched', location: { type: 'Point', coordinates: [120.97, 14.61] }, reportedAt: new Date() });
  const otherIncident = await Incident.create({ incidentCode: 'FW69-RES-TRACK-2', reportSource: 'resident_app', reportedBy: otherResident.user._id, incidentType: 'structure_fire', description: 'Other owner incident', severity: 'high', status: 'dispatched', location: { type: 'Point', coordinates: [120.97, 14.61] }, reportedAt: new Date() });
  const teamA = await Team.create({ teamName: 'Alpha', teamCode: 'A-1', members: [responderA.user._id], leader: responderA.user._id });
  const teamB = await Team.create({ teamName: 'Bravo', teamCode: 'B-1', members: [responderB.user._id], leader: responderB.user._id });
  const assignmentA = await Assignment.create({ incident: incident._id, team: teamA._id, responders: [responderA.user._id], status: 'en_route' });
  const assignmentB = await Assignment.create({ incident: incident._id, team: teamB._id, responders: [responderB.user._id], status: 'accepted', reinforcementRequested: true });
  const unrelatedAssignment = await Assignment.create({ incident: otherIncident._id, team: teamB._id, responders: [responderB.user._id], status: 'en_route' });
  const now = new Date();
  await ResponderLocation.create([
    { incident: incident._id, assignment: assignmentA._id, team: teamA._id, responder: responderA.user._id, location: { type: 'Point', coordinates: [120.975, 14.615] }, accuracyMeters: 8, capturedAt: now, receivedAt: now },
    { incident: incident._id, assignment: assignmentB._id, team: teamB._id, responder: responderB.user._id, location: { type: 'Point', coordinates: [120.976, 14.616] }, accuracyMeters: 22, capturedAt: new Date(now.getTime() - 45_000), receivedAt: new Date(now.getTime() - 45_000) },
    { incident: otherIncident._id, assignment: unrelatedAssignment._id, team: teamB._id, responder: responderB.user._id, location: { type: 'Point', coordinates: [120.99, 14.62] }, accuracyMeters: 5, capturedAt: now, receivedAt: now },
  ]);

  const path = `/api/tracking/residents/me/incidents/${incident._id}/responders`;
  const response = await request(app).get(path).set('Authorization', `Bearer ${ownerToken}`);
  assert.equal(response.status, 200);
  assert.equal(response.body.data.locations.length, 2);
  assert.deepEqual(new Set(response.body.data.locations.map((row) => row.teamName)), new Set(['Alpha', 'Bravo']));
  assert.equal(response.body.data.locations.some((row) => row.stale), true);
  assert.equal(Object.hasOwn(response.body.data.locations[0], 'responderId'), false);
  assert.equal(response.body.data.locations[0].route, null);
  assert.equal(new Set(response.body.data.locations.map((row) => row.trackingId)).size, 2);
  assert.equal((await request(app).get(`/api/tracking/residents/me/incidents/${otherIncident._id}/responders`).set('Authorization', `Bearer ${ownerToken}`)).status, 404);
  assert.equal((await request(app).get(path).set('Authorization', `Bearer ${otherToken}`)).status, 404);
  assert.equal((await request(app).get(path).set('Authorization', `Bearer ${officialToken}`)).status, 403);
  assert.notEqual((await request(app).get(path).set('Authorization', `Bearer ${guestToken}`)).status, 200);

  assignmentB.status = 'completed';
  await assignmentB.save();
  const afterReassignment = await request(app).get(path).set('Authorization', `Bearer ${ownerToken}`);
  assert.equal(afterReassignment.status, 200);
  assert.deepEqual(afterReassignment.body.data.locations.map((row) => row.teamName), ['Alpha']);
  incident.status = 'resolved';
  await incident.save();
  assert.equal((await request(app).get(path).set('Authorization', `Bearer ${ownerToken}`)).status, 404);
});
