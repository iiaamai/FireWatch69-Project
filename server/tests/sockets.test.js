import test, { before, after, beforeEach } from 'node:test';
import assert from 'node:assert/strict';
import { createServer } from 'node:http';
import { Server } from 'socket.io';
import { io as createClient } from 'socket.io-client';
import request from 'supertest';
import app from '../src/app.js';
import { initSockets } from '../src/sockets/index.js';
import { setIo } from '../src/sockets/realtime.js';
import { signAccessToken } from '../src/utils/token.js';
import { createTestUser } from './helpers/factories.js';
import { connectTestDb, clearTestDb, closeTestDb } from './helpers/db.js';
import { Team } from '../src/models/Team.js';
import { ROLES } from '../src/constants/roles.js';

let server;
let io;
let url;

before(async () => {
  await connectTestDb();
  server = createServer(app);
  io = new Server(server);
  initSockets(io);
  setIo(io);
  await new Promise((resolve) => server.listen(0, resolve));
  url = `http://localhost:${server.address().port}`;
});

after(async () => {
  setIo(null);
  await new Promise((resolve) => io.close(resolve));
  await closeTestDb();
});

beforeEach(clearTestDb);

function connect(token) {
  return createClient(url, { forceNew: true, reconnection: false, auth: { token } });
}

test('socket rejects missing token', async () => {
  const socket = connect(null);
  const error = await new Promise((resolve) => socket.once('connect_error', resolve));
  assert.match(error.message, /session/i);
  socket.disconnect();
});

test('only officials receive a new guest incident event', async () => {
  const { user: official } = await createTestUser({ email: 'official@example.com', role: ROLES.BARANGAY_OFFICIAL });
  const { user: resident } = await createTestUser({ email: 'resident@example.com', role: ROLES.REGISTERED_RESIDENT });
  const officialSocket = connect(signAccessToken(official));
  const residentSocket = connect(signAccessToken(resident));
  await Promise.all([officialSocket, residentSocket].map((socket) => new Promise((resolve) => socket.once('connect', resolve))));
  const received = new Promise((resolve) => officialSocket.once('incident:created', resolve));
  let residentReceived = false;
  residentSocket.on('incident:created', () => { residentReceived = true; });
  const result = await request(server).post('/api/incidents').send({
    reportSource: 'guest_app',
    incidentType: 'structure_fire',
    description: 'Guest SOS',
    severity: 'high',
    location: { type: 'Point', coordinates: [120.97, 14.61] },
    reporterGuest: { name: 'Guest User' },
  });
  assert.equal(result.status, 201);
  const event = await received;
  assert.equal(event.incidentId, result.body.data.incident.id);
  assert.equal(event.reportSource, 'guest_app');
  assert.equal(Object.hasOwn(event, 'reporterGuest'), false);
  assert.equal(residentReceived, false);
  officialSocket.disconnect();
  residentSocket.disconnect();
});


test('manual On Scene update invalidates only the owned resident report, including reassignment and closure', async () => {
  const { user: owner } = await createTestUser({ email: 'owner.sync@example.com', role: ROLES.REGISTERED_RESIDENT });
  const { user: other } = await createTestUser({ email: 'other.sync@example.com', role: ROLES.REGISTERED_RESIDENT });
  const { user: responder } = await createTestUser({ email: 'responder.sync@example.com', role: ROLES.RESPONDER });
  const { user: official } = await createTestUser({ email: 'official.sync@example.com', role: ROLES.BARANGAY_OFFICIAL });
  const ownerSocket = connect(signAccessToken(owner));
  const otherSocket = connect(signAccessToken(other));
  const officialSocket = connect(signAccessToken(official));
  const clients = [ownerSocket, otherSocket, officialSocket];
  try {
    await Promise.all(clients.map((socket) => new Promise((resolve) => socket.once('connect', resolve))));
    let leaked = false;
    otherSocket.on('resident:incident:changed', () => { leaked = true; });
    officialSocket.on('resident:incident:changed', () => { leaked = true; });
    const created = await request(server).post('/api/incidents')
      .set('Authorization', 'Bearer ' + signAccessToken(owner))
      .send({ reportSource: 'resident_app', incidentType: 'structure_fire', description: 'Synthetic owner report', severity: 'high', location: { type: 'Point', coordinates: [120.97, 14.61] } });
    assert.equal(created.status, 201);
    const id = created.body.data.incident.id;
    const team = await Team.create({ teamName: 'Synthetic Owner Team', teamCode: 'SOT-1', leader: responder._id, members: [responder._id] });
    const assignedEvent = new Promise((resolve) => ownerSocket.once('resident:incident:changed', resolve));
    const assigned = await request(server).post('/api/incidents/' + id + '/assign')
      .set('Authorization', 'Bearer ' + signAccessToken(official)).send({ teamIds: [String(team._id)] });
    assert.equal(assigned.status, 200);
    assert.deepEqual(await assignedEvent, {incidentId: id});
    const ownerEvent = new Promise((resolve) => ownerSocket.once('resident:incident:changed', resolve));
    const officialEvent = new Promise((resolve) => officialSocket.once('incident:updated', resolve));
    const patch = await request(server).patch('/api/incidents/' + id + '/status')
      .set('Authorization', 'Bearer ' + signAccessToken(responder)).send({status:'on_scene', note:'Manual confirmation'});
    assert.equal(patch.status, 200);
    assert.deepEqual(await ownerEvent, {incidentId: id});
    assert.equal((await officialEvent).status, 'on_scene');
    const mine = await request(server).get('/api/incidents?scope=mine')
      .set('Authorization', 'Bearer ' + signAccessToken(owner));
    assert.equal(mine.body.data.incidents[0].status, 'on_scene');
    assert.equal(mine.body.data.incidents[0].assignments[0].teamName, team.teamName);
    const closedEvent = new Promise((resolve) => ownerSocket.once('resident:incident:changed', resolve));
    const closed = await request(server).patch('/api/incidents/' + id + '/status')
      .set('Authorization', 'Bearer ' + signAccessToken(official)).send({status:'closed'});
    assert.equal(closed.status, 200);
    assert.deepEqual(await closedEvent, {incidentId: id});
    await new Promise((resolve) => setTimeout(resolve, 70));
    assert.equal(leaked, false);
  } finally { clients.forEach((socket) => socket.disconnect()); }
});
