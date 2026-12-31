import { AppError } from '../utils/AppError.js';
import { Team } from '../models/Team.js';
import { User } from '../models/User.js';
import { Assignment } from '../models/Assignment.js';
import { Incident } from '../models/Incident.js';
import { IncidentEvent } from '../models/IncidentEvent.js';
import {
  ASSIGNMENT_STATUS,
  TEAM_AVAILABILITY,
} from '../constants/teams.js';
import { INCIDENT_EVENT_TYPE, INCIDENT_STATUS } from '../constants/incidents.js';
import { enrichIncidentPublicJson } from './incidentEnrichment.js';
import { parsePagination, paginationMeta } from '../utils/pagination.js';
import { applyMobileAssignmentListFilter, assertResponderCanUpdateIncident } from './mobileAccessService.js';
import {
  applyRecordStatusListFilter,
  assertNotArchivedRecord,
  markRecordArchived,
  markRecordRestored,
} from '../utils/recordArchive.js';
import { RECORD_STATUS } from '../constants/archive.js';
import { ROLES, ACCOUNT_STATUS } from '../constants/roles.js';
import { notifyOfficials, notifyResponders, notifyReportOwner } from './notificationEvents.js';
import { emitToIncidentOwner } from '../sockets/realtime.js';
import { createInAppNotification } from './notificationService.js';

const ACTIVE_ASSIGNMENT_STATUSES = [
  ASSIGNMENT_STATUS.ASSIGNED,
  ASSIGNMENT_STATUS.ACCEPTED,
  ASSIGNMENT_STATUS.EN_ROUTE,
  ASSIGNMENT_STATUS.ON_SCENE,
];

function buildListFilter(query) {
  const filter = {};
  applyRecordStatusListFilter(filter, query);
  if (query.availability) {
    filter.availability = query.availability;
  }
  const search = typeof query.search === 'string' ? query.search.trim() : '';
  if (search) {
    const escaped = search.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
    const regex = new RegExp(escaped, 'i');
    filter.$or = [{ teamName: regex }, { teamCode: regex }, { department: regex }];
  }
  return filter;
}

export async function getActiveAssignmentForTeam(teamId) {
  return Assignment.findOne({
    team: teamId,
    status: { $in: ACTIVE_ASSIGNMENT_STATUSES },
    recordStatus: { $ne: RECORD_STATUS.ARCHIVED },
  }).sort({ assignedAt: -1 });
}

export async function getActiveAssignmentsByTeamIds(teamIds) {
  if (!teamIds.length) return new Map();
  const rows = await Assignment.find({
    team: { $in: teamIds },
    status: { $in: ACTIVE_ASSIGNMENT_STATUSES },
    recordStatus: { $ne: RECORD_STATUS.ARCHIVED },
  }).sort({ assignedAt: -1 });
  const map = new Map();
  rows.forEach((row) => {
    const key = row.team.toString();
    if (!map.has(key)) map.set(key, row);
  });
  return map;
}

export async function listTeams(query) {
  const { page, limit, skip } = parsePagination(query);
  const filter = buildListFilter(query);
  const [total, rows] = await Promise.all([
    Team.countDocuments(filter),
    Team.find(filter)
      .sort({ teamName: 1 })
      .skip(skip)
      .limit(limit)
      .populate('leader', 'fullName')
      .populate('members', 'fullName email'),
  ]);
  const ids = rows.map((r) => r._id);
  const assignmentMap = await getActiveAssignmentsByTeamIds(ids);
  const teams = rows.map((team) => {
    const json = team.toPublicJSON();
    const active = assignmentMap.get(json.id);
    return {
      ...json,
      leaderUser: team.leader?.fullName
        ? { id: team.leader._id.toString(), fullName: team.leader.fullName }
        : null,
      memberUsers: (team.members ?? [])
        .filter((m) => m && typeof m === 'object' && m.fullName)
        .map((m) => ({ id: m._id.toString(), fullName: m.fullName, email: m.email ?? '' })),
      activeAssignment: active ? active.toPublicJSON() : null,
    };
  });
  return { teams, meta: paginationMeta(page, limit, total) };
}

export async function listTeamResponderOptions() {
  const users = await User.find({ role: ROLES.RESPONDER, accountStatus: ACCOUNT_STATUS.ACTIVE })
    .select('fullName email')
    .sort({ fullName: 1 });
  return users.map((user) => ({ id: user._id.toString(), name: user.fullName, email: user.email ?? '' }));
}

export async function getTeamResponderDetails(id) {
  const user = await User.findOne({ _id: id, role: ROLES.RESPONDER });
  if (!user || user.accountStatus === ACCOUNT_STATUS.ARCHIVED) {
    throw new AppError('Responder account not found', 404);
  }
  return user.toSafeJSON();
}

export async function getTeamById(id) {
  const team = await Team.findById(id)
    .populate('leader', 'fullName phoneNumber')
    .populate('members', 'fullName phoneNumber email');
  if (!team) throw new AppError('Team not found', 404);
  const active = await getActiveAssignmentForTeam(team._id);
  const json = team.toPublicJSON();
  return {
    team: {
      ...json,
      leaderUser: team.leader?.fullName
        ? {
            id: team.leader._id.toString(),
            fullName: team.leader.fullName,
            phoneNumber: team.leader.phoneNumber ?? '',
          }
        : null,
      memberUsers: (team.members ?? [])
        .filter((m) => m && typeof m === 'object' && m.fullName)
        .map((m) => ({
          id: m._id.toString(),
          fullName: m.fullName,
          email: m.email ?? '',
          phoneNumber: m.phoneNumber ?? '',
        })),
    },
    activeAssignment: active ? active.toPublicJSON() : null,
  };
}

export async function createTeam(payload, actorId) {
  assertValidRoster(payload);
  const team = await Team.create({
    ...payload,
    createdBy: actorId,
  });
  return presentTeamMembers(team);
}

export async function updateTeam(id, payload) {
  const team = await Team.findById(id);
  if (!team) throw new AppError('Team not found', 404);
  assertNotArchivedRecord(team, 'Team');
  assertValidRoster({ ...team.toObject(), ...payload });
  Object.assign(team, payload);
  await team.save();
  const active = await getActiveAssignmentForTeam(team._id);
  return {
    team: await presentTeamMembers(team),
    activeAssignment: active ? active.toPublicJSON() : null,
  };
}

async function presentTeamMembers(team) {
  await team.populate('leader', 'fullName email');
  await team.populate('members', 'fullName email');
  return {
    ...team.toPublicJSON(),
    leaderUser: team.leader?.fullName ? { id: team.leader._id.toString(), fullName: team.leader.fullName, email: team.leader.email ?? '' } : null,
    memberUsers: (team.members ?? []).filter((member) => member?.fullName).map((member) => ({
      id: member._id.toString(), fullName: member.fullName, email: member.email ?? '',
    })),
  };
}

function assertValidRoster(payload) {
  const members = payload.members ?? [];
  if (members.length > 5) throw new AppError('A team can have at most 5 responders.', 400);
  const memberIds = members.map((member) => member.toString());
  if (new Set(memberIds).size !== memberIds.length) throw new AppError('A responder can only appear once on a team.', 400);
  if (payload.leader && memberIds.length && !memberIds.includes(payload.leader.toString())) {
    throw new AppError('The team leader must be included in the team roster.', 400);
  }
}

export async function archiveTeamById(id, actorId) {
  const team = await Team.findById(id);
  if (!team) throw new AppError('Team not found', 404);
  if (team.recordStatus === RECORD_STATUS.ARCHIVED) {
    throw new AppError('Team is already archived', 400);
  }
  const active = await getActiveAssignmentForTeam(team._id);
  if (active) {
    throw new AppError('Cannot archive a team with an active assignment', 409);
  }
  markRecordArchived(team, actorId);
  await team.save();
  return { id: team._id.toString(), archived: true };
}

export async function restoreTeamById(id) {
  const team = await Team.findById(id);
  if (!team) throw new AppError('Team not found', 404);
  if (team.recordStatus !== RECORD_STATUS.ARCHIVED) {
    throw new AppError('Team is not archived', 400);
  }
  markRecordRestored(team);
  await team.save();
  const active = await getActiveAssignmentForTeam(team._id);
  return {
    team: team.toPublicJSON(),
    activeAssignment: active ? active.toPublicJSON() : null,
  };
}

export async function deleteTeamById(id, actorId) {
  return archiveTeamById(id, actorId);
}

async function appendIncidentEvent(incidentId, eventType, actorId, note, newValue) {
  await IncidentEvent.create({
    incident: incidentId,
    eventType,
    actor: actorId,
    note,
    newValue,
    occurredAt: new Date(),
  });
}

export async function assignTeamToIncident(incidentId, teamIds, actorId) {
  const uniqueTeamIds = [...new Set(teamIds.map(String))];
  const incident = await Incident.findById(incidentId);
  if (!incident) throw new AppError('Incident not found', 404);
  const teams = await Team.find({ _id: { $in: uniqueTeamIds } });
  if (teams.length !== uniqueTeamIds.length) throw new AppError('One or more teams were not found.', 404);
  const conflicts = [];
  const existingForIncident = await Assignment.find({ incident: incidentId, status: { $in: ACTIVE_ASSIGNMENT_STATUSES } });
  const existingTeamIds = new Set(existingForIncident.map((assignment) => assignment.team.toString()));
  for (const team of teams) {
    assertNotArchivedRecord(team, 'Team');
    if (team.availability === TEAM_AVAILABILITY.UNAVAILABLE) throw new AppError(`${team.teamName} is unavailable.`, 400);
    const active = await getActiveAssignmentForTeam(team._id);
    if (active && active.incident.toString() !== incidentId) {
      const assignedIncident = await Incident.findById(active.incident).select('incidentCode');
      conflicts.push(`${team.teamName} is already assigned to ${assignedIncident?.incidentCode ?? 'another active incident'}`);
    }
  }
  if (conflicts.length) throw new AppError(conflicts.join('. '), 409);

  const requestedReinforcementAssignments = existingForIncident.filter((assignment) => assignment.reinforcementRequested);

  const createdAssignments = [];
  for (const team of teams) {
    if (existingTeamIds.has(team._id.toString())) continue;
    const assignment = await Assignment.create({
      incident: incidentId,
      team: team._id,
      assignedBy: actorId,
      responders: team.members?.length ? team.members : team.leader ? [team.leader] : [],
      status: ASSIGNMENT_STATUS.ASSIGNED,
      assignedAt: new Date(),
    });
    createdAssignments.push(assignment);
    team.availability = TEAM_AVAILABILITY.ASSIGNED;
    await team.save();
    if (!incident.currentAssignment) incident.currentAssignment = assignment._id.toString();
    await appendIncidentEvent(incidentId, INCIDENT_EVENT_TYPE.ASSIGNED, actorId, `${team.teamName} dispatched`, {
      teamId: team._id.toString(), assignmentId: assignment._id.toString(), status: INCIDENT_STATUS.DISPATCHED,
    });
  }
  if (createdAssignments.length) {
    await Promise.all(requestedReinforcementAssignments.map(async (assignment) => {
      assignment.reinforcementRequested = false;
      await assignment.save();
    }));
  }
  incident.dispatchFailed = false;
  if (
    [INCIDENT_STATUS.SUBMITTED, INCIDENT_STATUS.UNDER_REVIEW, INCIDENT_STATUS.VERIFIED].includes(
      incident.status
    )
  ) {
    incident.status = INCIDENT_STATUS.DISPATCHED;
  }
  await incident.save();

  if (createdAssignments.length) emitToIncidentOwner(incident);

  await Promise.all(createdAssignments.map((assignment) => notifyResponders({
    type: 'dispatched', title: 'New incident assignment', message: `Your team was assigned to ${incident.incidentCode}. Respond immediately.`, incidentId: incident._id,
  }, assignment.responders))).catch(() => {});
  if (createdAssignments.length) {
    await notifyReportOwner({ type: 'dispatched', title: 'Response dispatched', message: `A response team was dispatched to ${incident.incidentCode}.`, incidentId: incident._id }, incident.reportedBy).catch(() => {});
    await Promise.all(requestedReinforcementAssignments.map((assignment) => notifyResponders({
      type: 'reinforcement_assigned', title: 'Reinforcement assigned', message: `Additional response team assigned to ${incident.incidentCode}.`, incidentId: incident._id,
    }, assignment.responders))).catch(() => {});
  }

  const activeAssignments = await Assignment.find({ incident: incidentId, status: { $in: ACTIVE_ASSIGNMENT_STATUSES } });
  return {
    assignment: createdAssignments[0]?.toPublicJSON() ?? null,
    assignments: createdAssignments.map((assignment) => assignment.toPublicJSON()),
    assignedTeamIds: activeAssignments.map((assignment) => assignment.team.toString()),
    incident: await enrichIncidentPublicJson(incident),
    team: teams[0]?.toPublicJSON() ?? null,
    teams: teams.map((team) => team.toPublicJSON()),
  };
}

export async function listAssignments(query, user = null) {
  const { page, limit, skip } = parsePagination(query);
  let filter = {};
  applyRecordStatusListFilter(filter, query);
  if (query.teamId) filter.team = query.teamId;
  if (query.incidentId) filter.incident = query.incidentId;
  if (query.status) filter.status = query.status;
  if (user) {
    filter = await applyMobileAssignmentListFilter(filter, user);
  }

  const [total, rows] = await Promise.all([
    Assignment.countDocuments(filter),
    Assignment.find(filter).sort({ assignedAt: -1 }).skip(skip).limit(limit),
  ]);
  return {
    assignments: rows.map((r) => r.toPublicJSON()),
    meta: paginationMeta(page, limit, total),
  };
}

export async function requestAssignmentReinforcement(assignmentId, payload, user) {
  const assignment = await Assignment.findById(assignmentId);
  if (!assignment) {
    throw new AppError('Assignment not found', 404);
  }
  assertNotArchivedRecord(assignment, 'Assignment');
  await assertResponderCanUpdateIncident(user, assignment.incident.toString());
  assignment.reinforcementRequested = true;
  assignment.reinforcementNotes =
    typeof payload.notes === 'string' && payload.notes.trim() ? payload.notes.trim() : null;
  await assignment.save();
  const incident = await Incident.findById(assignment.incident).select('incidentCode');
  await notifyOfficials({ type: 'reinforcement_requested', title: 'Reinforcement requested', message: `A responder requested another team for ${incident?.incidentCode ?? 'an incident'}.`, incidentId: assignment.incident }, user._id).catch(() => {});
  return assignment.toPublicJSON();
}

export async function decideAssignmentReinforcement(assignmentId, approve, user) {
  if (!TEAM_OFFICIAL_ROLES.includes(user.role)) throw new AppError('Insufficient permissions', 403);
  if (typeof approve !== 'boolean') throw new AppError('An approval decision is required', 400);
  const assignment = await Assignment.findById(assignmentId);
  if (!assignment) throw new AppError('Assignment not found', 404);
  assertNotArchivedRecord(assignment, 'Assignment');
  if (!assignment.reinforcementRequested) throw new AppError('No reinforcement request is pending', 409);
  assignment.reinforcementRequested = false;
  if (!approve) assignment.reinforcementNotes = null;
  await assignment.save();
  const responders = await User.find({ _id: { $in: assignment.responders }, role: ROLES.RESPONDER, accountStatus: ACCOUNT_STATUS.ACTIVE }).select('_id');
  const incident = await Incident.findById(assignment.incident).select('incidentCode');
  await Promise.all(responders.map((responder) => createInAppNotification({
    type: approve ? 'reinforcement_reviewed' : 'reinforcement_declined',
    title: approve ? 'Reinforcement request reviewed' : 'Reinforcement request declined',
    message: approve
      ? `Your reinforcement request for ${incident?.incidentCode ?? 'the incident'} was approved and is being assigned.`
      : `Your reinforcement request for ${incident?.incidentCode ?? 'the incident'} was declined.`,
    incidentId: assignment.incident,
  }, responder._id)));
  return assignment.toPublicJSON();
}
