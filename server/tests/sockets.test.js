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
