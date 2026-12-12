import test, { before, after, beforeEach } from 'node:test';
import assert from 'node:assert/strict';
import jwt from 'jsonwebtoken';
import request from 'supertest';
import app from '../src/app.js';
import { connectTestDb, clearTestDb, closeTestDb } from './helpers/db.js';
import { createTestUser } from './helpers/factories.js';
import { signAccessToken } from '../src/utils/token.js';
import { ROLES } from '../src/constants/roles.js';
import mongoose from 'mongoose';
import { Assignment } from '../src/models/Assignment.js';
import { Incident } from '../src/models/Incident.js';
import { RoomServiceClient, TrackType } from 'livekit-server-sdk';

const guestBody = {
  reportSource: 'guest_app',
  incidentType: 'structure_fire',
  description: 'Guest SOS',
  severity: 'high',
  location: { type: 'Point', coordinates: [120.97, 14.61] },
  reporterGuest: { name: 'Guest User' },
};

before(async () => {
  process.env.LIVEKIT_URL = 'wss://example.livekit.cloud';
  process.env.LIVEKIT_API_KEY = 'test-key';
  process.env.LIVEKIT_API_SECRET = 'test-secret-long-enough-for-livekit';
  await connectTestDb();
});

after(async () => {
  await closeTestDb();
  delete process.env.LIVEKIT_URL;
  delete process.env.LIVEKIT_API_KEY;
  delete process.env.LIVEKIT_API_SECRET;
});

beforeEach(clearTestDb);

test('guest credential publishes only to its incident and expires', async () => {
  const first = await request(app).post('/api/incidents').send(guestBody);
  const second = await request(app).post('/api/incidents').send(guestBody);
  assert.equal(first.status, 201);
  const credential = first.body.data.guestLiveCredential;
  assert.ok(credential);
  const incidentId = first.body.data.incident.id;

  const allowed = await request(app)
    .post(`/api/incidents/${incidentId}/live/token`)
    .send({ guestLiveCredential: credential });
  assert.equal(allowed.status, 200);
  assert.equal(allowed.body.data.url, process.env.LIVEKIT_URL);
  const claims = jwt.verify(allowed.body.data.token, process.env.LIVEKIT_API_SECRET);
  assert.equal(claims.video.room, `incident-${incidentId}`);
  assert.equal(claims.video.canPublish, true);
  assert.equal(claims.video.canSubscribe, false);
  assert.ok(claims.exp - Math.floor(Date.now() / 1000) <= 600);

  const wrongIncident = await request(app)
    .post(`/api/incidents/${second.body.data.incident.id}/live/token`)
    .send({ guestLiveCredential: credential });
  assert.equal(wrongIncident.status, 403);

  const expired = jwt.sign(
    { incidentId, purpose: 'publish-live' },
    process.env.JWT_ACCESS_SECRET || 'dev-access-secret-change-me',
    { audience: 'firewatch-guest-live', expiresIn: -1 },
  );
  const denied = await request(app)
    .post(`/api/incidents/${incidentId}/live/token`)
    .send({ guestLiveCredential: expired });
  assert.equal(denied.status, 403);
});

test('resident owner can publish, another resident cannot', async () => {
  const { user: owner } = await createTestUser({ email: 'owner@example.com' });
  const { user: other } = await createTestUser({ email: 'other@example.com' });
  const created = await request(app)
    .post('/api/incidents')
    .set('Authorization', `Bearer ${signAccessToken(owner)}`)
    .send({ ...guestBody, reportSource: 'resident_app', reporterGuest: undefined });
  assert.equal(created.status, 201);
  assert.equal(created.body.data.guestLiveCredential, undefined);
  const path = `/api/incidents/${created.body.data.incident.id}/live/token`;
  const allowed = await request(app).post(path)
    .set('Authorization', `Bearer ${signAccessToken(owner)}`).send({});
  assert.equal(allowed.status, 200);
  const denied = await request(app).post(path)
    .set('Authorization', `Bearer ${signAccessToken(other)}`).send({});
  assert.equal(denied.status, 403);
});

test('officials and assigned responders receive view-only tokens', async () => {
  const created = await request(app).post('/api/incidents').send(guestBody);
  const path = `/api/incidents/${created.body.data.incident.id}/live/token`;
  const { user: official } = await createTestUser({ email: 'official@example.com', role: ROLES.BARANGAY_OFFICIAL });
  const { user: admin } = await createTestUser({ email: 'admin@example.com', role: ROLES.SYSTEM_ADMIN });
  const { user: responder } = await createTestUser({ email: 'responder@example.com', role: ROLES.RESPONDER });
  const allowed = await request(app).get(path)
    .set('Authorization', `Bearer ${signAccessToken(official)}`);
  assert.equal(allowed.status, 200);
  const claims = jwt.verify(allowed.body.data.token, process.env.LIVEKIT_API_SECRET);
  assert.equal(claims.video.canPublish, false);
  assert.equal(claims.video.canSubscribe, true);
  const adminView = await request(app).get(path)
    .set('Authorization', `Bearer ${signAccessToken(admin)}`);
  assert.equal(adminView.status, 200);
  assert.equal(adminView.headers['cache-control'], 'no-store');
  const denied = await request(app).get(path)
    .set('Authorization', `Bearer ${signAccessToken(responder)}`);
  assert.equal(denied.status, 403);
  const assignment = await Assignment.create({
    incident: created.body.data.incident.id,
    team: new mongoose.Types.ObjectId(),
    responders: [responder._id],
    status: 'assigned',
  });
  await Incident.findByIdAndUpdate(created.body.data.incident.id, {
    currentAssignment: String(assignment._id),
  });
  const assigned = await request(app).get(path)
    .set('Authorization', `Bearer ${signAccessToken(responder)}`);
  assert.equal(assigned.status, 200);
  const responderClaims = jwt.verify(assigned.body.data.token, process.env.LIVEKIT_API_SECRET);
  assert.equal(responderClaims.video.canPublish, false);
  assert.equal(responderClaims.video.canSubscribe, true);
  assert.notEqual(responderClaims.sub, claims.sub);
  const refreshed = await request(app).get(path)
    .set('Authorization', `Bearer ${signAccessToken(responder)}`);
  assert.equal(refreshed.status, 200);
  assert.equal(refreshed.headers['cache-control'], 'no-store');
  const freshClaims = jwt.verify(refreshed.body.data.token, process.env.LIVEKIT_API_SECRET);
  assert.notEqual(freshClaims.sub, responderClaims.sub);
  assert.equal(freshClaims.video.room, responderClaims.video.room);

  const { user: replacement } = await createTestUser({ email: 'replacement@example.com', role: ROLES.RESPONDER });
  const replacementAssignment = await Assignment.create({
    incident: created.body.data.incident.id,
    team: new mongoose.Types.ObjectId(),
    responders: [replacement._id],
    status: 'assigned',
  });
  await Incident.findByIdAndUpdate(created.body.data.incident.id, {
    currentAssignment: String(replacementAssignment._id),
  });
  const unassigned = await request(app).get(path)
    .set('Authorization', `Bearer ${signAccessToken(responder)}`);
  assert.equal(unassigned.status, 403);
  const replacementView = await request(app).get(path)
    .set('Authorization', `Bearer ${signAccessToken(replacement)}`);
  assert.equal(replacementView.status, 200);
  await Incident.findByIdAndUpdate(created.body.data.incident.id, { status: 'closed' });
  const closedView = await request(app).get(path)
    .set('Authorization', `Bearer ${signAccessToken(admin)}`);
  assert.equal(closedView.status, 409);
  assert.equal((await request(app).get(path)).status, 401);
});

test('dashboard lists only rooms with a reporter publishing video', async () => {
  const liveReport = await request(app).post('/api/incidents').send(guestBody);
  const idleReport = await request(app).post('/api/incidents').send(guestBody);
  const liveId = liveReport.body.data.incident.id;
  const idleId = idleReport.body.data.incident.id;
  const { user: official } = await createTestUser({ email: 'dashboard@example.com', role: ROLES.BARANGAY_OFFICIAL });
  const originalListRooms = RoomServiceClient.prototype.listRooms;
  const originalListParticipants = RoomServiceClient.prototype.listParticipants;
  RoomServiceClient.prototype.listRooms = async () => [
    { name: `incident-${liveId}` },
    { name: `incident-${idleId}` },
  ];
  RoomServiceClient.prototype.listParticipants = async (room) => room === `incident-${liveId}`
    ? [{ identity: `reporter-${liveId}`, tracks: [{ type: TrackType.VIDEO, muted: false }] }]
    : [{ identity: 'viewer-example', tracks: [] }];
  try {
    const response = await request(app).get('/api/incidents/live/active')
      .set('Authorization', `Bearer ${signAccessToken(official)}`);
    assert.equal(response.status, 200);
    assert.deepEqual(response.body.data.incidents.map((incident) => incident.id), [liveId]);
    assert.equal((await request(app).get('/api/incidents/live/active')).status, 401);
  } finally {
    RoomServiceClient.prototype.listRooms = originalListRooms;
    RoomServiceClient.prototype.listParticipants = originalListParticipants;
  }
});
