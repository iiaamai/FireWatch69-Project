import test, { before, after, beforeEach } from 'node:test';
import assert from 'node:assert/strict';
import request from 'supertest';
import app from '../src/app.js';
import { connectTestDb, clearTestDb, closeTestDb } from './helpers/db.js';
import { createTestUser } from './helpers/factories.js';
import { ROLES } from '../src/constants/roles.js';

before(async () => {
  await connectTestDb();
});

after(async () => {
  await closeTestDb();
});

beforeEach(async () => {
  await clearTestDb();
});

async function loginAsOfficial() {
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

const sampleIncidentBody = {
  reportSource: 'staff_encoded',
  incidentType: 'structure_fire',
  description: 'Test incident for API',
  severity: 'high',
  location: { type: 'Point', coordinates: [120.97, 14.61] },
  addressText: 'Test address',
};

test('GET /incidents without auth returns public active list', async () => {
  const res = await request(app).get('/api/incidents');
  assert.equal(res.status, 200);
  assert.equal(res.body.success, true);
  assert.ok(Array.isArray(res.body.data.incidents));
});

test('guest can POST incident without auth', async () => {
  const res = await request(app).post('/api/incidents').send({
    reportSource: 'guest_app',
    incidentType: 'structure_fire',
    description: 'Guest report',
    severity: 'high',
    location: { type: 'Point', coordinates: [120.97, 14.61] },
    addressText: 'Guest location',
    reporterGuest: { name: 'Guest User', phone: '09171234567' },
  });
  assert.equal(res.status, 201);
  assert.equal(res.body.data.incident.reportSource, 'guest_app');
});

test('GET /incidents returns paginated list for officials', async () => {
  const token = await loginAsOfficial();

  for (let i = 0; i < 3; i += 1) {
    await request(app)
      .post('/api/incidents')
      .set('Authorization', `Bearer ${token}`)
      .send({ ...sampleIncidentBody, description: `Incident ${i}` });
  }

  const res = await request(app)
    .get('/api/incidents?page=1&limit=2')
    .set('Authorization', `Bearer ${token}`);

  assert.equal(res.status, 200);
  assert.equal(res.body.success, true);
  assert.equal(res.body.data.incidents.length, 2);
  assert.equal(res.body.meta.page, 1);
  assert.equal(res.body.meta.limit, 2);
  assert.equal(res.body.meta.total, 3);
  assert.equal(res.body.meta.totalPages, 2);
});

test('POST /incidents creates record and GET /incidents/:id returns it', async () => {
  const token = await loginAsOfficial();
  const create = await request(app)
    .post('/api/incidents')
    .set('Authorization', `Bearer ${token}`)
    .send(sampleIncidentBody);

  assert.equal(create.status, 201);
  assert.ok(create.body.data.incident.incidentCode.startsWith('FW69-'));
  assert.equal(create.body.data.incident.status, 'submitted');

  const id = create.body.data.incident.id;
  const get = await request(app)
    .get(`/api/incidents/${id}`)
    .set('Authorization', `Bearer ${token}`);

  assert.equal(get.status, 200);
  assert.equal(get.body.data.incident.id, id);
});

test('PATCH /incidents/:id/status appends paginated events', async () => {
  const token = await loginAsOfficial();
  const create = await request(app)
    .post('/api/incidents')
    .set('Authorization', `Bearer ${token}`)
    .send(sampleIncidentBody);
  const id = create.body.data.incident.id;

  const patch = await request(app)
    .patch(`/api/incidents/${id}/status`)
    .set('Authorization', `Bearer ${token}`)
    .send({ status: 'verified', note: 'Verified by duty officer' });

  assert.equal(patch.status, 200);
  assert.equal(patch.body.data.incident.status, 'verified');

  const events = await request(app)
    .get(`/api/incidents/${id}/events?page=1&limit=10`)
    .set('Authorization', `Bearer ${token}`);

  assert.equal(events.status, 200);
  assert.ok(events.body.data.events.length >= 2);
  assert.equal(events.body.meta.total, events.body.data.events.length);
  const statusEvent = events.body.data.events.find((e) => e.eventType === 'status_changed');
  assert.ok(statusEvent);
  assert.equal(statusEvent.newValue.status, 'verified');
});

test('registered resident can list public active incidents', async () => {
  await createTestUser({
    email: 'resident@example.com',
    password: 'Password123!',
    role: ROLES.REGISTERED_RESIDENT,
  });
  const login = await request(app)
    .post('/api/auth/login')
    .send({ email: 'resident@example.com', password: 'Password123!' });

  const res = await request(app)
    .get('/api/incidents?scope=public')
    .set('Authorization', `Bearer ${login.body.data.accessToken}`);

  assert.equal(res.status, 200);
  assert.ok(Array.isArray(res.body.data.incidents));
});

test('system admin can archive incident and official cannot', async () => {
  const officialToken = await loginAsOfficial();
  const create = await request(app)
    .post('/api/incidents')
    .set('Authorization', `Bearer ${officialToken}`)
    .send(sampleIncidentBody);
  const id = create.body.data.incident.id;

  const officialDelete = await request(app)
    .delete(`/api/incidents/${id}`)
    .set('Authorization', `Bearer ${officialToken}`);
  assert.equal(officialDelete.status, 403);

  await createTestUser({
    email: 'admin@example.com',
    password: 'Password123!',
    role: ROLES.SYSTEM_ADMIN,
  });
  const adminLogin = await request(app)
    .post('/api/auth/login')
    .send({ email: 'admin@example.com', password: 'Password123!' });
  const adminToken = adminLogin.body.data.accessToken;

  const archive = await request(app)
    .delete(`/api/incidents/${id}`)
    .set('Authorization', `Bearer ${adminToken}`);
  assert.equal(archive.status, 200);
  assert.equal(archive.body.data.archived, true);

  const activeList = await request(app)
    .get('/api/incidents')
    .set('Authorization', `Bearer ${adminToken}`);
  assert.equal(activeList.body.meta.total, 0);

  const restore = await request(app)
    .post(`/api/incidents/${id}/restore`)
    .set('Authorization', `Bearer ${adminToken}`);
  assert.equal(restore.status, 200);
  assert.ok(restore.body.data.incident.id);
});
