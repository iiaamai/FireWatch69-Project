import test, { after, before, beforeEach } from 'node:test';
import assert from 'node:assert/strict';
import request from 'supertest';
import app from '../src/app.js';
import { connectTestDb, clearTestDb, closeTestDb } from './helpers/db.js';
import { createTestUser } from './helpers/factories.js';
import { PushSubscription } from '../src/models/PushSubscription.js';
import { Notification } from '../src/models/Notification.js';
import { ROLES } from '../src/constants/roles.js';
import { createIncident, updateIncidentStatus } from '../src/services/incidentService.js';
import { assignTeamToIncident, requestAssignmentReinforcement } from '../src/services/teamService.js';
import { Team } from '../src/models/Team.js';

before(async () => connectTestDb());
after(async () => closeTestDb());
beforeEach(async () => clearTestDb());

async function tokenFor(email, role) {
  const { user } = await createTestUser({ email, role, password: 'Password123!' });
  const response = await request(app).post('/api/auth/login').send({ email, password: 'Password123!' });
  return { user, token: response.body.data.accessToken };
}

test('push targets follow the authenticated installation owner and removal is account scoped', async () => {
  const owner = await tokenFor('push.owner@example.com', ROLES.RESPONDER);
  const outsider = await tokenFor('push.other@example.com', ROLES.RESPONDER);
  const target = 'synthetic-firebase-installation-id-123456789';
  assert.equal((await request(app).post('/api/notifications/push-target').set('Authorization', `Bearer ${owner.token}`).send({ token: target, platform: 'responder_android' })).status, 204);
  assert.equal((await PushSubscription.findOne({ token: target })).user.toString(), owner.user._id.toString());
  assert.equal((await request(app).post('/api/notifications/push-target').set('Authorization', `Bearer ${outsider.token}`).send({ token: target, platform: 'responder_android' })).status, 204);
  assert.equal((await PushSubscription.findOne({ token: target })).user.toString(), outsider.user._id.toString());
  assert.equal((await request(app).post('/api/notifications/push-target/remove').set('Authorization', `Bearer ${outsider.token}`).send({ token: target })).status, 204);
  assert.equal(await PushSubscription.countDocuments({ token: target }), 0);
  assert.equal((await request(app).post('/api/notifications/push-target/remove').set('Authorization', `Bearer ${owner.token}`).send({ token: target })).status, 204);
});

test('SOS and status changes persist role-scoped in-app alerts without Firebase settings', async () => {
  const official = (await createTestUser({ email: 'push.official@example.com', role: ROLES.BARANGAY_OFFICIAL })).user;
  const resident = (await createTestUser({ email: 'push.resident@example.com', role: ROLES.REGISTERED_RESIDENT })).user;
  const unrelated = (await createTestUser({ email: 'push.unrelated@example.com', role: ROLES.REGISTERED_RESIDENT })).user;
  const created = await createIncident({ incidentCode: 'FW69-PUSH-1', reportSource: 'resident_app', reportedBy: resident._id, incidentType: 'structure_fire', description: 'Synthetic test', severity: 'high', location: { type: 'Point', coordinates: [120.97, 14.61] } }, resident._id);
  assert.equal(await Notification.countDocuments({ recipient: official._id, type: 'new_incident' }), 1);
  assert.equal(await Notification.countDocuments({ recipient: resident._id, type: 'new_incident', title: 'Report received' }), 1);
  await updateIncidentStatus(created.id, { status: 'verified' }, official._id, ROLES.BARANGAY_OFFICIAL);
  assert.equal(await Notification.countDocuments({ recipient: resident._id, type: 'verified' }), 1);
  assert.equal(await Notification.countDocuments({ recipient: unrelated._id }), 0);
});

test('assignment and reinforcement produce responder and official alerts', async () => {
  const official = (await createTestUser({ email: 'push.dispatcher@example.com', role: ROLES.BARANGAY_OFFICIAL })).user;
  const responder = (await createTestUser({ email: 'push.responder@example.com', role: ROLES.RESPONDER })).user;
  const team = await Team.create({ teamName: 'Push Team', teamCode: 'PT-1', leader: responder._id, members: [responder._id] });
  const incident = await createIncident({ incidentCode: 'FW69-PUSH-2', reportSource: 'staff_encoded', incidentType: 'structure_fire', description: 'Synthetic dispatch', severity: 'high', location: { type: 'Point', coordinates: [120.97, 14.61] } }, official._id);
  const result = await assignTeamToIncident(incident.id, [team._id.toString()], official._id);
  assert.equal(await Notification.countDocuments({ recipient: responder._id, type: 'dispatched' }), 1);
  await requestAssignmentReinforcement(result.assignment.id, { notes: 'Synthetic request' }, responder);
  assert.equal(await Notification.countDocuments({ recipient: official._id, type: 'reinforcement_requested' }), 1);
});
