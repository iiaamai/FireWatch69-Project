import { Assignment } from '../models/Assignment.js';
import { Incident } from '../models/Incident.js';
import { ResponderLocation } from '../models/ResponderLocation.js';
import { AppError } from '../utils/AppError.js';
import { ASSIGNMENT_STATUS } from '../constants/teams.js';
import { INCIDENT_STATUS } from '../constants/incidents.js';
import { RECORD_STATUS } from '../constants/archive.js';
import { isIncidentOfficial, isRegisteredResident, isResponder } from '../constants/mobileAccess.js';
import { emitTracking, residentTrackingRow } from '../sockets/realtime.js';
import { advanceRoute } from './routeProgress.js';

const ACTIVE_ASSIGNMENTS = [ASSIGNMENT_STATUS.ASSIGNED, ASSIGNMENT_STATUS.ACCEPTED, ASSIGNMENT_STATUS.EN_ROUTE, ASSIGNMENT_STATUS.ON_SCENE];
const CLOSED_INCIDENTS = [INCIDENT_STATUS.RESOLVED, INCIDENT_STATUS.CLOSED, INCIDENT_STATUS.REJECTED];

async function assertTrackableIncident(incidentId) {
  const incident = await Incident.findById(incidentId).select('status recordStatus location reportedBy');
  if (!incident || incident.recordStatus === RECORD_STATUS.ARCHIVED) throw new AppError('Incident not found', 404);
  if (CLOSED_INCIDENTS.includes(incident.status)) throw new AppError('Tracking is unavailable for this incident', 409);
  return incident;
}

export async function saveResponderLocation(user, input) {
  const { incidentId, assignmentId, coordinates, accuracyMeters, capturedAt, uploadStartedAt, fixId, ageMs } = input;
  const receivedAt = new Date();
  if (!isResponder(user.role)) throw new AppError('Insufficient permissions', 403);
  const incident = await assertTrackableIncident(incidentId);
  const assignment = await Assignment.findOne({
    _id: assignmentId,
    incident: incidentId,
    responders: user._id,
    status: { $in: ACTIVE_ASSIGNMENTS },
    recordStatus: { $ne: RECORD_STATUS.ARCHIVED },
  }).select('_id incident team responders');
  if (!assignment) throw new AppError('Responder is not assigned to this active incident', 403);
  const captured = new Date(capturedAt);
  const now = receivedAt.getTime();
  const wallAge = now - captured.getTime();
  const skewAllowed = fixId && ageMs != null && Math.abs(wallAge) <= 300_000;
  if (!Number.isFinite(wallAge) || (!skewAllowed && (wallAge < -5000 || wallAge > 15000))) {
    throw new AppError('Location timestamp is invalid or stale', 400);
  }
  const upload = uploadStartedAt ? new Date(uploadStartedAt) : null;
  const timing = upload && upload >= captured && upload.getTime() <= now + 60_000 ? upload : null;
  const identity = { assignment: assignment._id, responder: user._id };
  for (let attempt = 0; attempt < 4; attempt++) {
  const prior = await ResponderLocation.findOne(identity);
  if (fixId && prior?.fixId === fixId) return { ...await describeLocation(prior), duplicate: true };
  if (prior && captured <= prior.capturedAt) throw new AppError('Out-of-order location update', 409);
  if (prior) {
    const elapsed = (captured - prior.capturedAt) / 1000;
    if (elapsed < 15 && distanceBetween(coordinates, prior.location.coordinates) >
        75 * elapsed + accuracyMeters + prior.accuracyMeters) {
      throw new AppError('Implausible location update', 400);
    }
  }
  const progress = prior?.route?.updatedAt ? advanceRoute(prior.route, input, prior, captured) : null;
  const version = prior?.sequence ?? 0;
  const location = await ResponderLocation.findOneAndUpdate(
    prior ? { ...identity, capturedAt: prior.capturedAt, ...(version ? { sequence: version } : { $or: [{ sequence: 0 }, { sequence: { $exists: false } }] }) } : { ...identity, capturedAt: { $exists: false } },
    {
      $set: {
        incident: assignment.incident,
        team: assignment.team,
        location: { type: 'Point', coordinates },
        accuracyMeters,
        capturedAt: captured,
        uploadStartedAt: timing,
        receivedAt,
        freshnessAt: skewAllowed && (wallAge < -5000 || wallAge > 15000) ? new Date(now - ageMs) : captured,
        ...(fixId ? { fixId } : {}),
        ...(progress ? { 'route.progress': progress } : {}),
      },
      ...(!fixId && prior?.fixId ? { $unset: { fixId: '' } } : {}),
      $inc: { sequence: 1 },
      $setOnInsert: { assignment: assignment._id, responder: user._id },
    },
    { upsert: !prior, new: true, runValidators: true, setDefaultsOnInsert: false },
  ).catch((error) => {
    if (error.code === 11000) return null;
    throw error;
  });
  if (!location) continue;
  const row = await describeLocation(location);
  emitTracking(incident, row, 'position', assignment.responders);
  return row;
  }
  throw new AppError('Tracking changed concurrently. Retry the latest fix.', 409);
}

async function describeLocation(location) {
  await location.populate([{ path: 'responder', select: 'fullName' }, { path: 'team', select: 'teamName teamCode' }]);
  return {
    ...location.toAuthorizedJSON(),
    responderName: location.responder?.fullName ?? 'Responder',
    teamName: location.team?.teamName ?? location.team?.teamCode ?? 'Response team',
  };
}

function distanceBetween(a, b) {
  const latitude = ((a[1] + b[1]) / 2) * Math.PI / 180;
  return Math.hypot((a[0] - b[0]) * 111320 * Math.cos(latitude), (a[1] - b[1]) * 111320);
}

export async function saveResponderRoute(user, { incidentId, assignmentId, coordinates, distanceMeters, durationSeconds, originCapturedAt, routeId }) {
  if (!isResponder(user.role)) throw new AppError('Insufficient permissions', 403);
  const incident = await assertTrackableIncident(incidentId);
  const assignment = await Assignment.findOne({
    _id: assignmentId, incident: incidentId, responders: user._id,
    status: { $in: ACTIVE_ASSIGNMENTS }, recordStatus: { $ne: RECORD_STATUS.ARCHIVED },
  }).select('_id responders');
  if (!assignment) throw new AppError('Responder is not assigned to this active incident', 403);
  const location = await ResponderLocation.findOne({ assignment: assignment._id, responder: user._id });
  if (routeId && location?.route?.revision === routeId) return { ...await describeLocation(location), duplicate: true };
  if (!location || Date.now() - location.receivedAt.getTime() > 120000) throw new AppError('A fresh responder location is required', 409);
  const near = (a, b) => distanceBetween(a, b) <= 500;
  if (!incident.location?.coordinates || !near(coordinates[0], location.location.coordinates) || !near(coordinates.at(-1), incident.location.coordinates)) {
    throw new AppError('Route endpoints do not match the active response', 400);
  }
  const revision = originCapturedAt ? new Date(originCapturedAt) : location.capturedAt;
  if (revision > location.capturedAt || location.capturedAt - revision > 30_000 ||
      Date.now() - location.receivedAt > 30_000) {
    throw new AppError('Route origin fix is invalid or stale', 400);
  }
  const updated = await ResponderLocation.findOneAndUpdate(
    { _id: location._id, $or: [{ 'route.originCapturedAt': null }, { 'route.originCapturedAt': { $lt: revision } }] },
    { $set: { route: { coordinates, distanceMeters, durationSeconds, originCapturedAt: revision, revision: routeId, updatedAt: new Date() } }, $inc: { sequence: 1 } },
    { new: true, runValidators: true },
  );
  if (!updated) {
    const latest = routeId ? await ResponderLocation.findOne({ _id: location._id, 'route.revision': routeId }) : null;
    if (latest) return { ...await describeLocation(latest), duplicate: true };
    throw new AppError('Out-of-order route update', 409);
  }
  const row = await describeLocation(updated);
  emitTracking(incident, row, 'route', assignment.responders);
  return row;
}

export async function listIncidentResponderLocations(user, incidentId) {
  const incident = await assertTrackableIncident(incidentId);
  const assignments = await Assignment.find({
    incident: incident._id,
    status: { $in: ACTIVE_ASSIGNMENTS },
    recordStatus: { $ne: RECORD_STATUS.ARCHIVED },
  }).select('_id team responders');
  if (!isIncidentOfficial(user.role)) {
    if (!isResponder(user.role) || !assignments.some((assignment) => assignment.responders.some((id) => id.equals(user._id)))) {
      throw new AppError('Not assigned to this incident', 403);
    }
    const ownAssignmentIds = assignments.filter((assignment) => assignment.responders.some((id) => id.equals(user._id))).map((assignment) => assignment._id);
    const ownTeamIds = assignments.filter((assignment) => ownAssignmentIds.some((id) => id.equals(assignment._id))).map((assignment) => assignment.team);
    const locations = await ResponderLocation.find({ assignment: { $in: ownAssignmentIds }, team: { $in: ownTeamIds } }).sort({ receivedAt: -1 });
    return locations.filter((location) => isAssignedLocation(assignments, location)).map((location) => location.toAuthorizedJSON());
  }
  const assignmentIds = assignments.map((assignment) => assignment._id);
  const locations = await ResponderLocation.find({ assignment: { $in: assignmentIds } })
    .populate('responder', 'fullName')
    .populate('team', 'teamName teamCode')
    .sort({ receivedAt: -1 });
  return locations.filter((location) => isAssignedLocation(assignments, location)).map((location) => ({
    ...location.toAuthorizedJSON(),
    responderName: location.responder?.fullName ?? 'Responder',
    teamName: location.team?.teamName ?? location.team?.teamCode ?? 'Response team',
  }));
}

export async function listActiveResponderLocations(user) {
  if (!isIncidentOfficial(user.role)) throw new AppError('Insufficient permissions', 403);
  const activeIncidents = await Incident.find({ status: { $nin: CLOSED_INCIDENTS }, recordStatus: { $ne: RECORD_STATUS.ARCHIVED } }).select('_id');
  if (!activeIncidents.length) return [];
  const locations = await ResponderLocation.find({ incident: { $in: activeIncidents.map((incident) => incident._id) } })
    .populate('responder', 'fullName')
    .populate('team', 'teamName teamCode')
    .sort({ receivedAt: -1 });
  const activeAssignments = await Assignment.find({ incident: { $in: activeIncidents.map((incident) => incident._id) }, status: { $in: ACTIVE_ASSIGNMENTS }, recordStatus: { $ne: RECORD_STATUS.ARCHIVED } }).select('_id responders');
  return locations.filter((location) => isAssignedLocation(activeAssignments, location)).map((location) => ({
    ...location.toAuthorizedJSON(),
    responderName: location.responder?.fullName ?? 'Responder',
    teamName: location.team?.teamName ?? location.team?.teamCode ?? 'Response team',
  }));
}

function isAssignedLocation(assignments, location) {
  const responder = location.responder?._id ?? location.responder;
  return assignments.some((assignment) => assignment._id.equals(location.assignment) &&
    assignment.responders.some((id) => id.equals(responder)));
}

export async function listResidentIncidentResponderLocations(user, incidentId) {
  if (!isRegisteredResident(user.role)) throw new AppError('Insufficient permissions', 403);
  const incident = await Incident.findOne({
    _id: incidentId,
    reportedBy: user._id,
    status: { $nin: CLOSED_INCIDENTS },
    recordStatus: { $ne: RECORD_STATUS.ARCHIVED },
  }).select('_id');
  if (!incident) throw new AppError('Incident not found', 404);
  const assignments = await Assignment.find({
    incident: incident._id,
    status: { $in: ACTIVE_ASSIGNMENTS },
    recordStatus: { $ne: RECORD_STATUS.ARCHIVED },
  }).select('_id team status responders');
  if (!assignments.length) return [];
  const byId = new Map(assignments.map((assignment) => [assignment._id.toString(), assignment]));
  const locations = await ResponderLocation.find({ incident: incident._id, assignment: { $in: assignments.map((assignment) => assignment._id) } })
    .populate('team', 'teamName teamCode')
    .sort({ receivedAt: -1 });
  const now = Date.now();
  return locations.filter((location) => byId.get(location.assignment.toString())?.responders.some((id) => id.equals(location.responder))).map((location) => {
    const assignment = byId.get(location.assignment.toString());
    return {
      ...residentTrackingRow(location.toAuthorizedJSON()),
      accuracyMeters: location.accuracyMeters,
      capturedAt: location.capturedAt.toISOString(),
      receivedAt: location.receivedAt.toISOString(),
      stale: now - location.receivedAt.getTime() > 30_000,
      teamName: location.team?.teamName ?? location.team?.teamCode ?? 'Response team',
      status: assignment?.status ?? 'assigned',
    };
  });
}
