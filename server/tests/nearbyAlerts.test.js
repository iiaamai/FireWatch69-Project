import test, { before, after, beforeEach } from 'node:test';
import assert from 'node:assert/strict';
import request from 'supertest';
import app from '../src/app.js';
import { connectTestDb, clearTestDb, closeTestDb } from './helpers/db.js';
import { createTestUser } from './helpers/factories.js';
import { ROLES } from '../src/constants/roles.js';
import { signAccessToken } from '../src/utils/token.js';
import { ResidentAlertPresence } from '../src/models/ResidentAlertPresence.js';
import { Notification } from '../src/models/Notification.js';
import { createIncident } from '../src/services/incidentService.js';
import { distanceMeters } from '../src/services/nearbyAlertService.js';

before(async () => connectTestDb());
after(async () => closeTestDb());
beforeEach(async () => clearTestDb());

test('nearby alerts use only opted-in fresh Resident positions within 1 km', async () => {
  assert.ok(distanceMeters([120.98, 14.6], [120.98, 14.608]) < 1000);
  assert.ok(distanceMeters([120.98, 14.6], [120.98, 14.61]) > 1000);
  const near = (await createTestUser({ email: 'near@example.com', role: ROLES.REGISTERED_RESIDENT })).user;
  const far = (await createTestUser({ email: 'far@example.com', role: ROLES.REGISTERED_RESIDENT })).user;
  const optedOut = (await createTestUser({ email: 'out@example.com', role: ROLES.REGISTERED_RESIDENT })).user;
  const responder = (await createTestUser({ email: 'response@example.com', role: ROLES.RESPONDER })).user;
  const publish = (user, latitude) => request(app).post('/api/notifications/nearby-presence')
    .set('Authorization', `Bearer ${signAccessToken(user)}`)
    .send({ enabled: true, longitude: 120.98, latitude, accuracyMeters: 25 });
  assert.equal((await publish(near, 14.608)).status, 204);
  assert.equal((await publish(far, 14.61)).status, 204);
  assert.equal((await publish(responder, 14.6)).status, 403);
  assert.equal((await request(app).post('/api/notifications/nearby-presence')
    .set('Authorization', `Bearer ${signAccessToken(optedOut)}`)
    .send({ enabled: false })).status, 204);
  await createIncident({ incidentCode: 'FW69-NEAR-1', reportSource: 'guest_app', incidentType: 'structure_fire', description: 'Synthetic nearby check', severity: 'high', location: { type: 'Point', coordinates: [120.98, 14.6] } }, null);
  assert.equal(await Notification.countDocuments({ recipient: near._id, type: 'new_incident' }), 1);
  assert.equal(await Notification.countDocuments({ recipient: far._id }), 0);
  assert.equal(await Notification.countDocuments({ recipient: optedOut._id }), 0);
  await ResidentAlertPresence.updateOne({ user: near._id }, { $set: { expiresAt: new Date(Date.now() - 1000) } });
  await createIncident({ incidentCode: 'FW69-NEAR-2', reportSource: 'guest_app', incidentType: 'structure_fire', description: 'Synthetic stale check', severity: 'high', location: { type: 'Point', coordinates: [120.98, 14.6] } }, null);
  assert.equal(await Notification.countDocuments({ recipient: near._id, type: 'new_incident' }), 1);
});
