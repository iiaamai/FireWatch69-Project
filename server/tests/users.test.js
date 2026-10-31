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

async function loginAs(overrides) {
  const { password } = await createTestUser(overrides);
  const res = await request(app)
    .post('/api/auth/login')
    .send({ email: overrides.email, password });
  return res.body.data.accessToken;
}

test('creating a user requires authentication', async () => {
  const res = await request(app)
    .post('/api/users')
    .send({
      fullName: 'New User',
      email: 'new@example.com',
      password: 'Password123!',
      role: ROLES.RESPONDER,
    });
  assert.equal(res.status, 401);
});

test('a non-admin cannot create a user', async () => {
  const token = await loginAs({
    email: 'responder@example.com',
    role: ROLES.RESPONDER,
  });
  const res = await request(app)
    .post('/api/users')
    .set('Authorization', `Bearer ${token}`)
    .send({
      fullName: 'New User',
      email: 'new@example.com',
      password: 'Password123!',
      role: ROLES.RESPONDER,
    });
  assert.equal(res.status, 403);
});

test('a system_admin can create a user', async () => {
  const token = await loginAs({
    email: 'admin@example.com',
    role: ROLES.SYSTEM_ADMIN,
  });
  const res = await request(app)
    .post('/api/users')
    .set('Authorization', `Bearer ${token}`)
    .send({
      fullName: 'New Responder',
      email: 'responder@example.com',
      password: 'Password123!',
      role: ROLES.RESPONDER,
    });
  assert.equal(res.status, 201);
  assert.equal(res.body.data.user.email, 'responder@example.com');
  assert.equal(res.body.data.user.role, ROLES.RESPONDER);
  assert.equal(res.body.data.user.passwordHash, undefined);
});

test('creating a duplicate email returns 409', async () => {
  const token = await loginAs({
    email: 'admin@example.com',
    role: ROLES.SYSTEM_ADMIN,
  });
  const payload = {
    fullName: 'Dup User',
    email: 'dup@example.com',
    password: 'Password123!',
    role: ROLES.RESPONDER,
  };
  const first = await request(app)
    .post('/api/users')
    .set('Authorization', `Bearer ${token}`)
    .send(payload);
  assert.equal(first.status, 201);

  const second = await request(app)
    .post('/api/users')
    .set('Authorization', `Bearer ${token}`)
    .send(payload);
  assert.equal(second.status, 409);
});

test('create user validation rejects a short password', async () => {
  const token = await loginAs({
    email: 'admin@example.com',
    role: ROLES.SYSTEM_ADMIN,
  });
  const res = await request(app)
    .post('/api/users')
    .set('Authorization', `Bearer ${token}`)
    .send({
      fullName: 'Short Pw',
      email: 'short@example.com',
      password: '123',
      role: ROLES.RESPONDER,
    });
  assert.equal(res.status, 400);
});

test('create user validation rejects password missing special character', async () => {
  const token = await loginAs({
    email: 'admin@example.com',
    role: ROLES.SYSTEM_ADMIN,
  });
  const res = await request(app)
    .post('/api/users')
    .set('Authorization', `Bearer ${token}`)
    .send({
      fullName: 'Weak Pw',
      email: 'weak@example.com',
      password: 'Password1',
      role: ROLES.RESPONDER,
    });
  assert.equal(res.status, 400);
});

test('a barangay official cannot list users', async () => {
  const token = await loginAs({
    email: 'official@example.com',
    role: ROLES.BARANGAY_OFFICIAL,
  });
  const res = await request(app)
    .get('/api/users')
    .set('Authorization', `Bearer ${token}`);
  assert.equal(res.status, 403);
});

test('an admin can list users', async () => {
  const token = await loginAs({
    email: 'admin@example.com',
    role: ROLES.SYSTEM_ADMIN,
  });
  const res = await request(app)
    .get('/api/users')
    .set('Authorization', `Bearer ${token}`);
  assert.equal(res.status, 200);
  assert.ok(Array.isArray(res.body.data.users));
  assert.equal(res.body.data.users.length, 1);
  assert.equal(res.body.meta.total, 1);
});

test('DELETE archives a user and restore brings them back', async () => {
  const token = await loginAs({
    email: 'admin@example.com',
    role: ROLES.SYSTEM_ADMIN,
  });
  const create = await request(app)
    .post('/api/users')
    .set('Authorization', `Bearer ${token}`)
    .send({
      fullName: 'Archive Me',
      email: 'archive@example.com',
      password: 'Password123!',
      role: ROLES.RESPONDER,
    });
  assert.equal(create.status, 201);
  const userId = create.body.data.user.id;

  const del = await request(app)
    .delete(`/api/users/${userId}`)
    .set('Authorization', `Bearer ${token}`);
  assert.equal(del.status, 200);
  assert.equal(del.body.data.archived, true);

  const activeList = await request(app)
    .get('/api/users')
    .set('Authorization', `Bearer ${token}`);
  assert.equal(activeList.body.meta.total, 1);

  const archivedList = await request(app)
    .get('/api/users?view=archived')
    .set('Authorization', `Bearer ${token}`);
  assert.equal(archivedList.status, 200);
  assert.equal(archivedList.body.meta.total, 1);
  assert.equal(archivedList.body.data.users[0].accountStatus, 'archived');

  const restore = await request(app)
    .post(`/api/users/${userId}/restore`)
    .set('Authorization', `Bearer ${token}`);
  assert.equal(restore.status, 200);
  assert.equal(restore.body.data.user.accountStatus, 'active');
});

test('PATCH /users/me updates profile fields for the signed-in user', async () => {
  const token = await loginAs({
    email: 'resident@example.com',
    role: ROLES.REGISTERED_RESIDENT,
  });
  const res = await request(app)
    .patch('/api/users/me')
    .set('Authorization', `Bearer ${token}`)
    .send({
      fullName: 'Updated Name',
      phoneNumber: '09171234567',
      homeAddress: '1450 Pritil St, Brgy. 69',
    });
  assert.equal(res.status, 200);
  assert.equal(res.body.data.user.fullName, 'Updated Name');
  assert.equal(res.body.data.user.phoneNumber, '09171234567');
  assert.equal(res.body.data.user.homeAddress, '1450 Pritil St, Brgy. 69');
});

test('PATCH /users/me ignores homeAddress for non-residents', async () => {
  const token = await loginAs({
    email: 'responder@example.com',
    role: ROLES.RESPONDER,
  });
  const res = await request(app)
    .patch('/api/users/me')
    .set('Authorization', `Bearer ${token}`)
    .send({
      fullName: 'Responder Updated',
      homeAddress: 'Should not stick',
    });
  assert.equal(res.status, 200);
  assert.equal(res.body.data.user.fullName, 'Responder Updated');
  assert.equal(res.body.data.user.homeAddress, undefined);
});
