import test, { before, after, beforeEach } from 'node:test';
import assert from 'node:assert/strict';
import request from 'supertest';
import app from '../src/app.js';
import { connectTestDb, clearTestDb, closeTestDb } from './helpers/db.js';
import { createTestUser } from './helpers/factories.js';
import { signAccessToken } from '../src/utils/token.js';
import { Assignment } from '../src/models/Assignment.js';
import { Incident } from '../src/models/Incident.js';
import { IncidentEvent } from '../src/models/IncidentEvent.js';
import { Team } from '../src/models/Team.js';
import { ROLES } from '../src/constants/roles.js';

before(connectTestDb);
after(closeTestDb);
beforeEach(clearTestDb);

test('explicit departure is idempotent and reinforcement never regresses the incident', async () => {
  const incident = await Incident.create({ incidentCode: 'QA-DEPARTURE', reportSource: 'staff_encoded',
    incidentType: 'structure_fire', description: 'Synthetic dispatch', severity: 'high',
    status: 'dispatched', location: { type: 'Point', coordinates: [120.97, 14.61] }, reportedAt: new Date() });
  async function response(label) {
    const { user } = await createTestUser({ email: label + '@example.invalid', role: ROLES.RESPONDER });
    const team = await Team.create({ teamName: label, teamCode: label, members: [user._id], leader: user._id });
    const assignment = await Assignment.create({ incident: incident._id, team: team._id, responders: [user._id] });
    return { user, assignment };
  }
  const original = await response('Original');
  const extra = await response('Reinforcement');
  const depart = ({ assignment, user }) => request(app).post(`/api/teams/assignments/${assignment._id}/depart`)
    .set('Authorization', 'Bearer ' + signAccessToken(user));
  assert.equal((await depart({ ...original, user: extra.user })).status, 403);
  const first = await depart(original);
  assert.equal(first.status, 200);
  assert.equal(first.body.data.assignment.status, 'en_route');
  assert.equal(first.body.data.incident.status, 'responding');
  assert.equal((await depart(original)).body.data.assignment.enRouteAt, first.body.data.assignment.enRouteAt);
  assert.equal(await IncidentEvent.countDocuments({ incident: incident._id, 'newValue.status': 'responding' }), 1);
  await Incident.updateOne({ _id: incident._id }, { $set: { status: 'on_scene' } });
  const reinforcement = await depart(extra);
  assert.equal(reinforcement.status, 200);
  assert.equal(reinforcement.body.data.assignment.status, 'en_route');
  assert.equal(reinforcement.body.data.incident.status, 'on_scene');
  assert.equal((await Assignment.findById(original.assignment._id)).status, 'en_route');
  await Incident.updateOne({ _id: incident._id }, { $set: { status: 'closed' } });
  assert.equal((await depart(extra)).status, 409);
});
