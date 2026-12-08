import test, { before, after, beforeEach } from 'node:test';
import assert from 'node:assert/strict';
import request from 'supertest';
import app from '../src/app.js';
import { connectTestDb, clearTestDb, closeTestDb } from './helpers/db.js';
import { createTestUser } from './helpers/factories.js';
import { signAccessToken } from '../src/utils/token.js';
import { ROLES, ACCOUNT_STATUS } from '../src/constants/roles.js';
import { Incident } from '../src/models/Incident.js';
import { IncidentEvent } from '../src/models/IncidentEvent.js';
import { Team } from '../src/models/Team.js';
import { EvacuationCenter } from '../src/models/EvacuationCenter.js';
import { User } from '../src/models/User.js';

before(connectTestDb);
after(closeTestDb);
beforeEach(clearTestDb);

async function adminRequest(body) {
  const { user } = await createTestUser({ email: 'admin@example.com', role: ROLES.SYSTEM_ADMIN });
  return request(app).post('/api/bulk-records')
    .set('Authorization', `Bearer ${signAccessToken(user)}`).send(body);
}

test('only a system admin can bulk archive', async () => {
  const { user } = await createTestUser();
  const result = await request(app).post('/api/bulk-records')
    .set('Authorization', `Bearer ${signAccessToken(user)}`)
    .send({ entity: 'users', action: 'archive', ids: [String(user._id)] });
  assert.equal(result.status, 403);
});

test('bulk purge rejects active records without deleting any selected record', async () => {
  const archived = await createTestUser({ email: 'archived@example.com', accountStatus: ACCOUNT_STATUS.ARCHIVED });
  const active = await createTestUser({ email: 'active@example.com' });
  const ids = [String(archived.user._id), String(active.user._id)];
  const result = await adminRequest({ entity: 'users', action: 'purge', ids });
  assert.equal(result.status, 409);
  assert.equal(await User.countDocuments({ _id: { $in: ids } }), 2);
});

test('bulk incident archive and purge remove the record and its events', async () => {
  const { user: admin } = await createTestUser({ email: 'admin@example.com', role: ROLES.SYSTEM_ADMIN });
  const created = await request(app).post('/api/incidents').send({
    reportSource: 'guest_app', incidentType: 'structure_fire', description: 'Test fire',
    severity: 'high', location: { type: 'Point', coordinates: [120.97, 14.61] },
    reporterGuest: { name: 'Guest User' },
  });
  assert.equal(created.status, 201);
  const id = created.body.data.incident.id;
  const send = (action) => request(app).post('/api/bulk-records')
    .set('Authorization', `Bearer ${signAccessToken(admin)}`)
    .send({ entity: 'incidents', action, ids: [id] });
  assert.equal((await send('purge')).status, 409);
  const archived = await send('archive');
  assert.equal(archived.status, 200);
  assert.deepEqual(archived.body.data.succeeded, [id]);
  assert.equal((await Incident.findById(id)).recordStatus, 'archived');
  const purged = await send('purge');
  assert.equal(purged.status, 200);
  assert.equal(await Incident.findById(id), null);
  assert.equal(await IncidentEvent.countDocuments({ incident: id }), 0);
});

test('bulk archive and purge work for teams, centers, and users', async () => {
  const { user: admin } = await createTestUser({ email: 'admin@example.com', role: ROLES.SYSTEM_ADMIN });
  const { user: resident } = await createTestUser({ email: 'resident@example.com' });
  const team = await Team.create({ teamName: 'Test team' });
  const center = await EvacuationCenter.create({
    centerName: 'Test center', location: { type: 'Point', coordinates: [120.97, 14.61] },
  });
  for (const [entity, id, Model] of [
    ['teams', String(team._id), Team],
    ['centers', String(center._id), EvacuationCenter],
    ['users', String(resident._id), User],
  ]) {
    const send = (action) => request(app).post('/api/bulk-records')
      .set('Authorization', `Bearer ${signAccessToken(admin)}`)
      .send({ entity, action, ids: [id] });
    assert.equal((await send('archive')).status, 200, `${entity} archive`);
    assert.equal((await send('purge')).status, 200, `${entity} purge`);
    assert.equal(await Model.findById(id), null);
  }
});
