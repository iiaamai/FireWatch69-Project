import test, { before, after, beforeEach } from 'node:test';
import assert from 'node:assert/strict';
import request from 'supertest';
import app from '../src/app.js';
import { connectTestDb, clearTestDb, closeTestDb } from './helpers/db.js';
import { createTestUser } from './helpers/factories.js';
import { ROLES } from '../src/constants/roles.js';
import { Team } from '../src/models/Team.js';
import { Incident } from '../src/models/Incident.js';
import { Assignment } from '../src/models/Assignment.js';

before(async () => {
  await connectTestDb();
});

after(async () => {
  await closeTestDb();
});

beforeEach(async () => {
  await clearTestDb();
});

async function officialToken() {
  await createTestUser({
    email: 'official@example.com',
    password: 'Password123!',
    role: ROLES.BARANGAY_OFFICIAL,
  });
  const login = await request(app)
    .post('/api/auth/login')
    .send({ email: 'official@example.com', password: 'Password123!' });
  return login.body.data.accessToken;
}

test('GET /teams requires auth', async () => {
  const res = await request(app).get('/api/teams');
  assert.equal(res.status, 401);
});

test('official can create and list teams with pagination', async () => {
  const token = await officialToken();
  const create = await request(app)
    .post('/api/teams')
    .set('Authorization', `Bearer ${token}`)
    .send({
      teamName: 'Engine 1',
      teamCode: 'ENG-1',
      availability: 'available',
      stationLocation: { type: 'Point', coordinates: [120.97, 14.61] },
    });
  assert.equal(create.status, 201);

  const list = await request(app)
    .get('/api/teams?page=1&limit=10')
    .set('Authorization', `Bearer ${token}`);
  assert.equal(list.status, 200);
  assert.equal(list.body.data.teams.length, 1);
  assert.equal(list.body.meta.total, 1);
});

test('POST /incidents/:id/assign creates assignment and dispatches incident', async () => {
  const token = await officialToken();
  const team = await Team.create({
    teamName: 'Rescue 1',
    teamCode: 'R-1',
    availability: 'available',
    stationLocation: { type: 'Point', coordinates: [120.97, 14.61] },
  });
  const incident = await Incident.create({
    incidentCode: 'FW69-2026-0999',
    reportSource: 'staff_encoded',
    incidentType: 'structure_fire',
    description: 'Test',
    severity: 'high',
    status: 'verified',
    location: { type: 'Point', coordinates: [120.971, 14.611] },
    reportedAt: new Date(),
  });

  const res = await request(app)
    .post(`/api/incidents/${incident._id}/assign`)
    .set('Authorization', `Bearer ${token}`)
    .send({ teamId: team._id.toString() });

  assert.equal(res.status, 200);
  assert.equal(res.body.data.incident.status, 'dispatched');
  assert.ok(res.body.data.assignment.teamId);
});

test('responder GET /teams/assignments/list returns scoped assignments', async () => {
  const { user: responder } = await createTestUser({
    email: 'responder.assign@example.com',
    password: 'Password123!',
    role: ROLES.RESPONDER,
    fullName: 'Test Responder',
  });
  const team = await Team.create({
    teamName: 'Brgy Test Brigade',
    teamCode: 'BT-1',
    leader: responder._id,
    members: [responder._id],
    availability: 'assigned',
    stationLocation: { type: 'Point', coordinates: [120.976, 14.615] },
  });
  const incident = await Incident.create({
    incidentCode: 'FW69-2026-0888',
    reportSource: 'staff_encoded',
    incidentType: 'structure_fire',
    description: 'Assignment list test',
    severity: 'medium',
    status: 'on_scene',
    location: { type: 'Point', coordinates: [120.981, 14.613] },
    reportedAt: new Date(),
  });
  await Assignment.create({
    incident: incident._id,
    team: team._id,
    responders: [responder._id],
    status: 'on_scene',
    assignedAt: new Date(),
  });

  const login = await request(app)
    .post('/api/auth/login')
    .send({ email: 'responder.assign@example.com', password: 'Password123!' });
  assert.equal(login.status, 200);
  const token = login.body.data.accessToken;

  const list = await request(app)
    .get('/api/teams/assignments/list?page=1&limit=10&view=active')
    .set('Authorization', `Bearer ${token}`);

  assert.equal(list.status, 200);
  assert.ok(Array.isArray(list.body.data.assignments));
  assert.equal(list.body.data.assignments.length, 1);
  assert.equal(list.body.data.assignments[0].incidentId, incident._id.toString());
  assert.equal(list.body.data.assignments[0].teamId, team._id.toString());
});
