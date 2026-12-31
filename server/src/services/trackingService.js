import { Assignment } from '../models/Assignment.js';
import { Incident } from '../models/Incident.js';
import { ResponderLocation } from '../models/ResponderLocation.js';
import { AppError } from '../utils/AppError.js';
import { ASSIGNMENT_STATUS } from '../constants/teams.js';
import { INCIDENT_STATUS } from '../constants/incidents.js';
import { RECORD_STATUS } from '../constants/archive.js';
import { isIncidentOfficial, isRegisteredResident, isResponder } from '../constants/mobileAccess.js';

const ACTIVE_ASSIGNMENTS = [ASSIGNMENT_STATUS.ASSIGNED, ASSIGNMENT_STATUS.ACCEPTED, ASSIGNMENT_STATUS.EN_ROUTE, ASSIGNMENT_STATUS.ON_SCENE];
const CLOSED_INCIDENTS = [INCIDENT_STATUS.RESOLVED, INCIDENT_STATUS.CLOSED, INCIDENT_STATUS.REJECTED];

async function assertTrackableIncident(incidentId) {
  const incident = await Incident.findById(incidentId).select('status recordStatus location');
  if (!incident || incident.recordStatus === RECORD_STATUS.ARCHIVED) throw new AppError('Incident not found', 404);
  if (CLOSED_INCIDENTS.includes(incident.status)) throw new AppError('Tracking is unavailable for this incident', 409);
  return incident;
}

export async function saveResponderLocation(user, { incidentId, assignmentId, coordinates, accuracyMeters, capturedAt }) {
  if (!isResponder(user.role)) throw new AppError('Insufficient permissions', 403);
  await assertTrackableIncident(incidentId);
  const assignment = await Assignment.findOne({
    _id: assignmentId,
    incident: incidentId,
    responders: user._id,
    status: { $in: ACTIVE_ASSIGNMENTS },
    recordStatus: { $ne: RECORD_STATUS.ARCHIVED },
  }).select('_id incident team responders');
  if (!assignment) throw new AppError('Responder is not assigned to this active incident', 403);
  const captured = new Date(capturedAt);
  const now = Date.now();
  if (!Number.isFinite(captured.getTime()) || captured.getTime() > now + 60_000 || captured.getTime() < now - 120_000) {
    throw new AppError('Location timestamp is invalid or stale', 400);
  }
  const prior = await ResponderLocation.findOne({ assignment: assignment._id, responder: user._id }).select('capturedAt');
  if (prior && captured <= prior.capturedAt) throw new AppError('Out-of-order location update', 409);
  const receivedAt = new Date();
  const location = await ResponderLocation.findOneAndUpdate(
    { assignment: assignment._id, responder: user._id },
    {
      $set: {
        incident: assignment.incident,
        team: assignment.team,
        location: { type: 'Point', coordinates },
        accuracyMeters,
        capturedAt: captured,
        receivedAt,
      },
      $setOnInsert: { assignment: assignment._id, responder: user._id },
    },
    { upsert: true, new: true, runValidators: true },
  );
  return location.toAuthorizedJSON();
}

export async function saveResponderRoute(user, { incidentId, assignmentId, coordinates, distanceMeters, durationSeconds }) {
  if (!isResponder(user.role)) throw new AppError('Insufficient permissions', 403);
  const incident = await assertTrackableIncident(incidentId);
  const assignment = await Assignment.findOne({
    _id: assignmentId, incident: incidentId, responders: user._id,
    status: { $in: ACTIVE_ASSIGNMENTS }, recordStatus: { $ne: RECORD_STATUS.ARCHIVED },
  }).select('_id');
  if (!assignment) throw new AppError('Responder is not assigned to this active incident', 403);
  const location = await ResponderLocation.findOne({ assignment: assignment._id, responder: user._id });
  if (!location || Date.now() - location.receivedAt.getTime() > 120000) throw new AppError('A fresh responder location is required', 409);
  const near = (a, b) => {
    const latitude = ((a[1] + b[1]) / 2) * Math.PI / 180;
    return Math.hypot((a[0] - b[0]) * 111320 * Math.cos(latitude), (a[1] - b[1]) * 111320) <= 500;
  };
  if (!incident.location?.coordinates || !near(coordinates[0], location.location.coordinates) || !near(coordinates.at(-1), incident.location.coordinates)) {
    throw new AppError('Route endpoints do not match the active response', 400);
  }
  location.route = { coordinates, distanceMeters, durationSeconds, updatedAt: new Date() };
  await location.save();
  return location.toAuthorizedJSON();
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
    return locations.map((location) => location.toAuthorizedJSON());
  }
  const assignmentIds = assignments.map((assignment) => assignment._id);
  const locations = await ResponderLocation.find({ assignment: { $in: assignmentIds } })
    .populate('responder', 'fullName')
    .populate('team', 'teamName teamCode')
    .sort({ receivedAt: -1 });
  return locations.map((location) => ({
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
  const activeAssignments = await Assignment.find({ incident: { $in: activeIncidents.map((incident) => incident._id) }, status: { $in: ACTIVE_ASSIGNMENTS }, recordStatus: { $ne: RECORD_STATUS.ARCHIVED } }).select('_id');
  const allowed = new Set(activeAssignments.map((assignment) => assignment._id.toString()));
  return locations.filter((location) => allowed.has(location.assignment.toString())).map((location) => ({
    ...location.toAuthorizedJSON(),
    responderName: location.responder?.fullName ?? 'Responder',
    teamName: location.team?.teamName ?? location.team?.teamCode ?? 'Response team',
  }));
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
  }).select('_id team status');
  if (!assignments.length) return [];
  const byId = new Map(assignments.map((assignment) => [assignment._id.toString(), assignment]));
  const locations = await ResponderLocation.find({ incident: incident._id, assignment: { $in: assignments.map((assignment) => assignment._id) } })
    .populate('team', 'teamName teamCode')
    .sort({ receivedAt: -1 });
  const now = Date.now();
  return locations.map((location) => {
    const assignment = byId.get(location.assignment.toString());
    return {
      coordinates: [...location.location.coordinates],
      accuracyMeters: location.accuracyMeters,
      capturedAt: location.capturedAt.toISOString(),
      receivedAt: location.receivedAt.toISOString(),
      stale: now - location.receivedAt.getTime() > 30_000,
      teamName: location.team?.teamName ?? location.team?.teamCode ?? 'Response team',
      status: assignment?.status ?? 'assigned',
    };
  });
}
