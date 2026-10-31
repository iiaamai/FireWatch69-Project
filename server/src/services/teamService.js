import { AppError } from '../utils/AppError.js';
import { Team } from '../models/Team.js';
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
      .populate('members', 'fullName'),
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
        .map((m) => ({ id: m._id.toString(), fullName: m.fullName })),
      activeAssignment: active ? active.toPublicJSON() : null,
    };
  });
  return { teams, meta: paginationMeta(page, limit, total) };
}

export async function getTeamById(id) {
  const team = await Team.findById(id)
    .populate('leader', 'fullName phoneNumber')
    .populate('members', 'fullName phoneNumber');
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
          phoneNumber: m.phoneNumber ?? '',
        })),
    },
    activeAssignment: active ? active.toPublicJSON() : null,
  };
}

export async function createTeam(payload, actorId) {
  const team = await Team.create({
    ...payload,
    createdBy: actorId,
  });
  return team.toPublicJSON();
}

export async function updateTeam(id, payload) {
  const team = await Team.findById(id);
  if (!team) throw new AppError('Team not found', 404);
  assertNotArchivedRecord(team, 'Team');
  Object.assign(team, payload);
  await team.save();
  const active = await getActiveAssignmentForTeam(team._id);
  return {
    team: team.toPublicJSON(),
    activeAssignment: active ? active.toPublicJSON() : null,
  };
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

export async function assignTeamToIncident(incidentId, teamId, actorId) {
  const [incident, team] = await Promise.all([
    Incident.findById(incidentId),
    Team.findById(teamId),
  ]);
  if (!incident) throw new AppError('Incident not found', 404);
  if (!team) throw new AppError('Team not found', 404);
  assertNotArchivedRecord(team, 'Team');
  if (team.availability === TEAM_AVAILABILITY.UNAVAILABLE) {
    throw new AppError('Team is unavailable', 400);
  }

  const priorForIncident = await Assignment.find({
    incident: incidentId,
    status: { $in: ACTIVE_ASSIGNMENT_STATUSES },
  });
  await Promise.all(
    priorForIncident.map(async (a) => {
      a.status = ASSIGNMENT_STATUS.CANCELLED;
      await a.save();
      const prevTeam = await Team.findById(a.team);
      if (prevTeam && prevTeam._id.toString() !== teamId) {
        const otherActive = await getActiveAssignmentForTeam(prevTeam._id);
        if (!otherActive) {
          prevTeam.availability = TEAM_AVAILABILITY.AVAILABLE;
          await prevTeam.save();
        }
      }
    })
  );

  const assignment = await Assignment.create({
    incident: incidentId,
    team: teamId,
    assignedBy: actorId,
    responders: team.members?.length ? team.members : team.leader ? [team.leader] : [],
    status: ASSIGNMENT_STATUS.ASSIGNED,
    assignedAt: new Date(),
  });

  team.availability = TEAM_AVAILABILITY.ASSIGNED;
  await team.save();

  incident.currentAssignment = assignment._id.toString();
  incident.dispatchFailed = false;
  if (
    [INCIDENT_STATUS.SUBMITTED, INCIDENT_STATUS.UNDER_REVIEW, INCIDENT_STATUS.VERIFIED].includes(
      incident.status
    )
  ) {
    incident.status = INCIDENT_STATUS.DISPATCHED;
  }
  await incident.save();

  await appendIncidentEvent(
    incidentId,
    INCIDENT_EVENT_TYPE.ASSIGNED,
    actorId,
    `${team.teamName} dispatched`,
    { teamId, assignmentId: assignment._id.toString(), status: incident.status }
  );

  return {
    assignment: assignment.toPublicJSON(),
    incident: await enrichIncidentPublicJson(incident),
    team: team.toPublicJSON(),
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
  return assignment.toPublicJSON();
}
