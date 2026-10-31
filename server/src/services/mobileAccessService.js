import mongoose from 'mongoose';
import { AppError } from '../utils/AppError.js';
import { Assignment } from '../models/Assignment.js';
import { Team } from '../models/Team.js';
import { Incident } from '../models/Incident.js';
import { INCIDENT_STATUS } from '../constants/incidents.js';
import {
  isIncidentOfficial,
  isRegisteredResident,
  isResponder,
  isTeamOfficial,
  PUBLIC_ACTIVE_INCIDENT_STATUSES,
} from '../constants/mobileAccess.js';
import { ASSIGNMENT_STATUS } from '../constants/teams.js';
import { RECORD_STATUS } from '../constants/archive.js';

const ACTIVE_ASSIGNMENT_STATUSES = [
  ASSIGNMENT_STATUS.ASSIGNED,
  ASSIGNMENT_STATUS.ACCEPTED,
  ASSIGNMENT_STATUS.EN_ROUTE,
  ASSIGNMENT_STATUS.ON_SCENE,
];

export async function applyMobileIncidentListFilter(filter, user, query) {
  if (isIncidentOfficial(user.role)) {
    return filter;
  }

  if (isRegisteredResident(user.role)) {
    const scope = query.scope === 'mine' ? 'mine' : 'public';
    if (scope === 'mine') {
      return { ...filter, reportedBy: user._id };
    }
    return {
      ...filter,
      status: { $in: PUBLIC_ACTIVE_INCIDENT_STATUSES },
    };
  }

  if (isResponder(user.role)) {
    const incidentIds = await listResponderIncidentIds(user._id);
    if (!incidentIds.length) {
      return { ...filter, _id: { $in: [] } };
    }
    return { ...filter, _id: { $in: incidentIds } };
  }

  throw new AppError('Insufficient permissions', 403);
}

export async function listResponderIncidentIds(userId) {
  const uid = userId.toString();
  const teams = await Team.find({
    $or: [{ leader: userId }, { members: userId }],
    recordStatus: { $ne: RECORD_STATUS.ARCHIVED },
  }).select('_id');
  const teamIds = teams.map((t) => t._id);
  const orClauses = [{ responders: userId }];
  if (teamIds.length) {
    orClauses.push({ team: { $in: teamIds } });
  }
  const assignments = await Assignment.find({
    $or: orClauses,
    recordStatus: { $ne: RECORD_STATUS.ARCHIVED },
  }).select('incident');
  return [...new Set(assignments.map((a) => a.incident.toString()))];
}

export async function assertCanReadIncident(user, incidentDoc) {
  if (!incidentDoc) {
    throw new AppError('Incident not found', 404);
  }
  if (isIncidentOfficial(user.role)) {
    return;
  }

  const incidentId = incidentDoc._id.toString();

  if (isRegisteredResident(user.role)) {
    const isOwn = incidentDoc.reportedBy?.toString() === user._id.toString();
    const isPublicActive = PUBLIC_ACTIVE_INCIDENT_STATUSES.includes(incidentDoc.status);
    if (isOwn || isPublicActive) {
      return;
    }
    throw new AppError('Insufficient permissions', 403);
  }

  if (isResponder(user.role)) {
    const allowed = await listResponderIncidentIds(user._id);
    if (allowed.includes(incidentId)) {
      return;
    }
    throw new AppError('Insufficient permissions', 403);
  }

  throw new AppError('Insufficient permissions', 403);
}

export async function assertResponderCanUpdateIncident(user, incidentId) {
  if (!isResponder(user.role)) {
    throw new AppError('Insufficient permissions', 403);
  }
  const allowed = await listResponderIncidentIds(user._id);
  if (!allowed.includes(incidentId.toString())) {
    throw new AppError('Not assigned to this incident', 403);
  }
}

export async function findAssignmentForResponderOnIncident(userId, incidentId) {
  const teams = await Team.find({
    $or: [{ leader: userId }, { members: userId }],
  }).select('_id');
  const teamIds = teams.map((t) => t._id);
  const orClauses = [{ responders: userId }];
  if (teamIds.length) {
    orClauses.push({ team: { $in: teamIds } });
  }
  return Assignment.findOne({
    incident: incidentId,
    $or: orClauses,
    status: { $in: ACTIVE_ASSIGNMENT_STATUSES },
    recordStatus: { $ne: RECORD_STATUS.ARCHIVED },
  }).sort({ assignedAt: -1 });
}

export async function applyMobileAssignmentListFilter(filter, user) {
  if (isTeamOfficial(user.role)) {
    return filter;
  }
  if (!isResponder(user.role)) {
    throw new AppError('Insufficient permissions', 403);
  }
  const teams = await Team.find({
    $or: [{ leader: user._id }, { members: user._id }],
  }).select('_id');
  const teamIds = teams.map((t) => t._id);
  const orClauses = [{ responders: user._id }];
  if (teamIds.length) {
    orClauses.push({ team: { $in: teamIds } });
  }
  return { ...filter, $or: orClauses };
}

export async function assertCanReadTeam(user, teamId) {
  if (isTeamOfficial(user.role)) {
    return;
  }
  if (!isResponder(user.role)) {
    throw new AppError('Insufficient permissions', 403);
  }
  if (!mongoose.Types.ObjectId.isValid(teamId)) {
    throw new AppError('Team not found', 404);
  }
  const team = await Team.findById(teamId).select('leader members');
  if (!team) {
    throw new AppError('Team not found', 404);
  }
  const uid = user._id.toString();
  const isLeader = team.leader?.toString() === uid;
  const isMember = (team.members ?? []).some((m) => m.toString() === uid);
  if (isLeader || isMember) {
    return;
  }
  throw new AppError('Insufficient permissions', 403);
}

export function isPublicActiveIncident(incident) {
  return PUBLIC_ACTIVE_INCIDENT_STATUSES.includes(incident.status);
}

export async function getIncidentDocumentById(id) {
  return Incident.findById(id);
}
