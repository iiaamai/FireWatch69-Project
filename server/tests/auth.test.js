import test, { before, after, beforeEach } from 'node:test';
import assert from 'node:assert/strict';
import request from 'supertest';
import app from '../src/app.js';
import { connectTestDb, clearTestDb, closeTestDb } from './helpers/db.js';
import { createTestUser } from './helpers/factories.js';
import { ROLES, ACCOUNT_STATUS } from '../src/constants/roles.js';

before(async () => {
  await connectTestDb();
});

after(async () => {
  await closeTestDb();
});

beforeEach(async () => {
  await clearTestDb();
});

test('GET / returns API info', async () => {
  const res = await request(app).get('/');
  assert.equal(res.status, 200);
  assert.equal(res.body.success, true);
  assert.equal(res.body.data.health, '/api/health');
});

test('GET /health returns ok without db', async () => {
  const res = await request(app).get('/health');
  assert.equal(res.status, 200);
  assert.equal(res.body.data.status, 'ok');
  assert.equal(res.body.data.db, undefined);
});

test('GET /api/health returns ok without db', async () => {
  const res = await request(app).get('/api/health');
  assert.equal(res.status, 200);
  assert.equal(res.body.data.status, 'ok');
  assert.equal(res.body.data.db, undefined);
});

test('GET /api/health/ready pings the database', async () => {
  const res = await request(app).get('/api/health/ready');
  assert.equal(res.status, 200);
  assert.equal(res.body.data.status, 'ok');
  assert.equal(res.body.data.db, 'ok');
});

test('login with wrong password returns 401', async () => {
  await createTestUser({ email: 'a@example.com', password: 'Password123!' });
  const res = await request(app)
    .post('/api/auth/login')
    .send({ email: 'a@example.com', password: 'wrong-password' });
  assert.equal(res.status, 401);
  assert.equal(res.body.success, false);
});

test('login with valid credentials returns a token', async () => {
  await createTestUser({ email: 'a@example.com', password: 'Password123!' });
  const res = await request(app)
    .post('/api/auth/login')
    .send({ email: 'a@example.com', password: 'Password123!' });
  assert.equal(res.status, 200);
  assert.ok(res.body.data.accessToken);
  assert.equal(res.body.data.user.email, 'a@example.com');
  assert.equal(res.body.data.user.passwordHash, undefined);
});

test('login validation rejects malformed email', async () => {
  const res = await request(app)
    .post('/api/auth/login')
    .send({ email: 'not-an-email', password: 'x' });
  assert.equal(res.status, 400);
  assert.ok(Array.isArray(res.body.details));
});

test('login is blocked for non-active accounts', async () => {
  await createTestUser({
    email: 'suspended@example.com',
    password: 'Password123!',
    accountStatus: ACCOUNT_STATUS.SUSPENDED,
  });
  const res = await request(app)
    .post('/api/auth/login')
    .send({ email: 'suspended@example.com', password: 'Password123!' });
  assert.equal(res.status, 403);
});

test('resident self-register creates an active account and returns a token', async () => {
  const res = await request(app).post('/api/auth/register').send({
    accountType: 'registered_resident',
    fullName: 'Ana Guest',
    email: 'ana.guest@example.com',
    password: 'Password123!',
    phoneNumber: '09170001111',
    homeAddress: 'Juan Luna St, Tondo',
  });
  assert.equal(res.status, 201);
  assert.equal(res.body.data.user.role, ROLES.REGISTERED_RESIDENT);
  assert.equal(res.body.data.user.accountStatus, ACCOUNT_STATUS.ACTIVE);
  assert.equal(res.body.data.requiresActivation, false);
  assert.ok(res.body.data.accessToken);
  assert.equal(res.body.data.user.passwordHash, undefined);
});

test('responder self-register creates a pending account without a token', async () => {
  const res = await request(app).post('/api/auth/register').send({
    accountType: 'responder',
    fullName: 'Rico Brigade',
    email: 'rico.brigade@example.com',
    password: 'Password123!',
    departmentOrTeam: 'BFP Manila',
  });
  assert.equal(res.status, 201);
  assert.equal(res.body.data.user.role, ROLES.RESPONDER);
  assert.equal(res.body.data.user.accountStatus, ACCOUNT_STATUS.PENDING);
  assert.equal(res.body.data.requiresActivation, true);
  assert.equal(res.body.data.accessToken, undefined);

  const login = await request(app)
    .post('/api/auth/login')
    .send({ email: 'rico.brigade@example.com', password: 'Password123!' });
  assert.equal(login.status, 403);
});

test('register cannot set system_admin', async () => {
  const res = await request(app).post('/api/auth/register').send({
    accountType: 'system_admin',
    fullName: 'Nope',
    email: 'nope@example.com',
    password: 'Password123!',
  });
  assert.equal(res.status, 400);
});

test('GET /auth/me without a token returns 401', async () => {
  const res = await request(app).get('/api/auth/me');
  assert.equal(res.status, 401);
});

test('GET /auth/me with a valid token returns the user', async () => {
  await createTestUser({
    email: 'admin@example.com',
    password: 'Password123!',
    role: ROLES.SYSTEM_ADMIN,
  });
  const login = await request(app)
    .post('/api/auth/login')
    .send({ email: 'admin@example.com', password: 'Password123!' });

  const res = await request(app)
    .get('/api/auth/me')
    .set('Authorization', `Bearer ${login.body.data.accessToken}`);

  assert.equal(res.status, 200);
  assert.equal(res.body.data.user.email, 'admin@example.com');
  assert.equal(res.body.data.user.role, ROLES.SYSTEM_ADMIN);
});

test('GET /auth/me with an invalid token returns 401', async () => {
  const res = await request(app)
    .get('/api/auth/me')
    .set('Authorization', 'Bearer not.a.real.token');
  assert.equal(res.status, 401);
});

test('web login sets refresh cookie and omits refreshToken in JSON', async () => {
  await createTestUser({ email: 'web@example.com', password: 'Password123!' });
  const res = await request(app)
    .post('/api/auth/login')
    .set('X-Fw69-Client', 'web')
    .send({ email: 'web@example.com', password: 'Password123!' });
  assert.equal(res.status, 200);
  assert.ok(res.body.data.accessToken);
  assert.equal(res.body.data.refreshToken, undefined);
  const cookies = res.headers['set-cookie'];
  assert.ok(cookies?.some((c) => c.startsWith('fw69_refresh=')));
});

test('mobile login returns refreshToken in JSON', async () => {
  await createTestUser({ email: 'mobile@example.com', password: 'Password123!' });
  const res = await request(app)
    .post('/api/auth/login')
    .set('X-Fw69-Client', 'resident')
    .send({ email: 'mobile@example.com', password: 'Password123!' });
  assert.equal(res.status, 200);
  assert.ok(res.body.data.accessToken);
  assert.ok(res.body.data.refreshToken);
});

test('refresh rotates tokens for mobile client', async () => {
  await createTestUser({ email: 'rotate@example.com', password: 'Password123!' });
  const login = await request(app)
    .post('/api/auth/login')
    .set('X-Fw69-Client', 'resident')
    .send({ email: 'rotate@example.com', password: 'Password123!' });
  const firstRefresh = login.body.data.refreshToken;
  assert.ok(firstRefresh);

  const refreshed = await request(app)
    .post('/api/auth/refresh')
    .set('X-Fw69-Client', 'resident')
    .send({ refreshToken: firstRefresh });
  assert.equal(refreshed.status, 200);
  assert.ok(refreshed.body.data.accessToken);
  assert.ok(refreshed.body.data.refreshToken);
  assert.notEqual(refreshed.body.data.refreshToken, firstRefresh);

  const reuse = await request(app)
    .post('/api/auth/refresh')
    .set('X-Fw69-Client', 'resident')
    .send({ refreshToken: firstRefresh });
  assert.equal(reuse.status, 401);
});

test('web refresh uses httpOnly cookie and rotates', async () => {
  await createTestUser({ email: 'cook@example.com', password: 'Password123!' });
  const agent = request.agent(app);
  const login = await agent
    .post('/api/auth/login')
    .set('X-Fw69-Client', 'web')
    .send({ email: 'cook@example.com', password: 'Password123!' });
  assert.equal(login.status, 200);

  const refreshed = await agent
    .post('/api/auth/refresh')
    .set('X-Fw69-Client', 'web')
    .send({});
  assert.equal(refreshed.status, 200);
  assert.ok(refreshed.body.data.accessToken);
  assert.equal(refreshed.body.data.refreshToken, undefined);
});

test('logout revokes mobile refresh token', async () => {
  await createTestUser({ email: 'out@example.com', password: 'Password123!' });
  const login = await request(app)
    .post('/api/auth/login')
    .set('X-Fw69-Client', 'resident')
    .send({ email: 'out@example.com', password: 'Password123!' });
  const refreshToken = login.body.data.refreshToken;

  const logout = await request(app)
    .post('/api/auth/logout')
    .send({ refreshToken });
  assert.equal(logout.status, 200);

  const refreshed = await request(app)
    .post('/api/auth/refresh')
    .set('X-Fw69-Client', 'resident')
    .send({ refreshToken });
  assert.equal(refreshed.status, 401);
});
