import mongoose from 'mongoose';
import { AppError } from '../utils/AppError.js';
import { Incident } from '../models/Incident.js';
import { IncidentEvent } from '../models/IncidentEvent.js';
import { Assignment } from '../models/Assignment.js';
import {
  isIncidentOfficial,
  isRegisteredResident,
  isResponder,
  RESPONDER_INCIDENT_STATUS_VALUES,
} from '../constants/mobileAccess.js';
import { REPORT_SOURCE, INCIDENT_EVENT_TYPE, INCIDENT_STATUS, INCIDENT_STATUS_VALUES } from '../constants/incidents.js';
import { ASSIGNMENT_STATUS } from '../constants/teams.js';
import { parsePagination, paginationMeta } from '../utils/pagination.js';
import { enrichIncidentsPublicJson, enrichIncidentPublicJson } from './incidentEnrichment.js';
import { applyRecordStatusListFilter, assertNotArchivedRecord, markRecordArchived, markRecordRestored } from '../utils/recordArchive.js';
import { RECORD_STATUS } from '../constants/archive.js';
import { Team } from '../models/Team.js';
import { getActiveAssignmentForTeam } from './teamService.js';
import { TEAM_AVAILABILITY } from '../constants/teams.js';
import { PUBLIC_ACTIVE_INCIDENT_STATUSES } from '../constants/mobileAccess.js';
import { applyMobileIncidentListFilter, assertResponderCanUpdateIncident } from './mobileAccessService.js';
import { notifyOfficials, notifyReportOwner, notifyResponders } from './notificationEvents.js';
import { emitDeparture, emitToIncidentOwner } from '../sockets/realtime.js';
import { notifyNearbyResidents } from './nearbyAlertService.js';
import { User } from '../models/User.js';

const ACTIVE_ASSIGNMENT_STATUSES = [
  ASSIGNMENT_STATUS.ASSIGNED,
  ASSIGNMENT_STATUS.ACCEPTED,
  ASSIGNMENT_STATUS.EN_ROUTE,
  ASSIGNMENT_STATUS.ON_SCENE,
];

function buildListFilter(query) {
  const filter = {};
  applyRecordStatusListFilter(filter, query);
  const statusesRaw = typeof query.statuses === 'string' ? query.statuses : '';
  if (statusesRaw.trim()) {
    const parts = statusesRaw
      .split(',')
      .map((s) => s.trim())
      .filter((s) => INCIDENT_STATUS_VALUES.includes(s));
    if (parts.length) {
      filter.status = { $in: parts };
    }
  } else if (query.status) {
    filter.status = query.status;
  }
  if (query.severity) {
    filter.severity = query.severity;
  }
  const search = typeof query.search === 'string' ? query.search.trim() : '';
  if (search) {
    const escaped = search.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
    const regex = new RegExp(escaped, 'i');
    filter.$or = [{ incidentCode: regex }, { addressText: regex }, { description: regex }];
  }
  if (query.from) {
    const fromDate = new Date(query.from);
    if (!Number.isNaN(fromDate.getTime())) {
      filter.reportedAt = { ...(filter.reportedAt ?? {}), $gte: fromDate };
    }
  }
  if (query.to) {
    const toDate = new Date(`${query.to}T23:59:59.999Z`);
    if (!Number.isNaN(toDate.getTime())) {
      filter.reportedAt = { ...(filter.reportedAt ?? {}), $lte: toDate };
    }
  }
  return filter;
}

async function applyTeamFilter(filter, teamId) {
  if (!teamId) return filter;
  const assignments = await Assignment.find({ team: teamId }).select('incident');
  const incidentIds = [...new Set(assignments.map((a) => a.incident.toString()))];
  if (!incidentIds.length) {
    return { ...filter, _id: { $in: [] } };
  }
  return { ...filter, _id: { $in: incidentIds } };
}

async function appendEvent({
  incidentId,
  eventType,
  actorId,
  previousValue = null,
  newValue = null,
  note = null,
  assignment = null,
  occurredAt = new Date(),
}) {
  return IncidentEvent.create({
    incident: incidentId,
    eventType,
    actor: actorId,
    previousValue,
    newValue,
    note,
    assignment,
    occurredAt,
  });
}

export async function listIncidents(query, user = null) {
  const { page, limit, skip } = parsePagination(query);
  let filter = buildListFilter(query);
  filter = await applyTeamFilter(filter, query.teamId);
  if (user === null && query.allowPublicAnonymous) {
    filter = {
      ...filter,
      status: { $in: PUBLIC_ACTIVE_INCIDENT_STATUSES },
    };
  } else if (user) {
    filter = await applyMobileIncidentListFilter(filter, user, query);
  }
  const [total, rows] = await Promise.all([
    Incident.countDocuments(filter),
    Incident.find(filter).sort({ reportedAt: -1, createdAt: -1 }).skip(skip).limit(limit),
  ]);
  return {
    incidents: await enrichIncidentsPublicJson(rows),
    meta: paginationMeta(page, limit, total),
  };
}

export async function getIncidentById(id) {
  const incident = await Incident.findById(id);
  if (!incident) {
    throw new AppError('Incident not found', 404);
  }
  return enrichIncidentPublicJson(incident);
}

export async function listIncidentEvents(incidentId, query) {
  const incident = await Incident.findById(incidentId).select('_id');
  if (!incident) {
    throw new AppError('Incident not found', 404);
  }
  const { page, limit, skip } = parsePagination(query);
  const filter = { incident: incidentId };
  applyRecordStatusListFilter(filter, query);
  const [total, rows] = await Promise.all([
    IncidentEvent.countDocuments(filter),
    IncidentEvent.find(filter).sort({ occurredAt: -1, createdAt: -1 }).skip(skip).limit(limit),
  ]);
  return {
    events: rows.map((row) => row.toPublicJSON()),
    meta: paginationMeta(page, limit, total),
  };
}

export async function createIncident(payload, actorId) {
  const {
    assignedTeamId,
    responseTimeMinutes,
    resolutionTimeMinutes,
    resolvedAt: resolvedAtRaw,
    ...rest
  } = payload;

  const reportedAt = rest.reportedAt ? new Date(rest.reportedAt) : new Date();
  let resolvedAt = resolvedAtRaw ? new Date(resolvedAtRaw) : null;
  if (!resolvedAt && resolutionTimeMinutes != null) {
    resolvedAt = new Date(reportedAt.getTime() + resolutionTimeMinutes * 60000);
  }

  const status = rest.status ?? INCIDENT_STATUS.SUBMITTED;
  const incident = await Incident.create({
    incidentCode: rest.incidentCode,
    reportSource: rest.reportSource,
    reportedBy: rest.reportedBy ?? actorId,
    incidentType: rest.incidentType,
    description: rest.description,
    severity: rest.severity,
    status,
    location: rest.location,
    addressText: rest.addressText,
    landmark: rest.landmark,
    peopleAffectedCount: rest.peopleAffectedCount,
    impact: rest.impact,
    reporterGuest: rest.reporterGuest,
    reportedAt,
    resolvedAt,
    dispatchFailed: rest.dispatchFailed,
  });

  await appendEvent({
    incidentId: incident._id,
    eventType: INCIDENT_EVENT_TYPE.SUBMITTED,
    actorId,
    newValue: { status: incident.status, severity: incident.severity },
    note: 'Incident record created',
    occurredAt: reportedAt,
  });

  if (assignedTeamId && mongoose.Types.ObjectId.isValid(assignedTeamId)) {
    const assignedAt =
      responseTimeMinutes != null
        ? new Date(reportedAt.getTime() + responseTimeMinutes * 60000)
        : reportedAt;
    const assignment = await Assignment.create({
      incident: incident._id,
      team: assignedTeamId,
      assignedBy: actorId,
      status: ASSIGNMENT_STATUS.COMPLETED,
      assignedAt,
    });
    incident.currentAssignment = assignment._id.toString();
    await incident.save();
  }

  await notifyOfficials({ type: 'new_incident', title: 'New SOS report', message: `Incident ${incident.incidentCode} needs review.`, incidentId: incident._id, severity: incident.severity }).catch(() => {});
  await notifyReportOwner({ type: 'new_incident', title: 'Report received', message: `Your report ${incident.incidentCode} was received.`, incidentId: incident._id }, incident.reportedBy).catch(() => {});
  await notifyNearbyResidents(incident).catch(() => {});
  return enrichIncidentPublicJson(incident);
}

export async function updateIncidentStatus(incidentId, { status, note, rejectionReason }, actorId, actorRole) {
  let incident = await Incident.findById(incidentId);
  if (!incident) {
    throw new AppError('Incident not found', 404);
  }
  assertNotArchivedRecord(incident, 'Incident');

  if (isResponder(actorRole)) {
    if (!RESPONDER_INCIDENT_STATUS_VALUES.includes(status)) {
      throw new AppError('Status not allowed for responders', 403);
    }
    await assertResponderCanUpdateIncident({ _id: actorId, role: actorRole }, incidentId);
  }

  if (incident.status === status) {
    throw new AppError('Incident is already in that status', 400);
  }

  const previousStatus = incident.status;
  const changes = { status };

  if (status === INCIDENT_STATUS.REJECTED) {
    changes.rejectionReason = rejectionReason ?? note ?? incident.rejectionReason;
  }

  if (status === INCIDENT_STATUS.RESOLVED || status === INCIDENT_STATUS.CLOSED) {
    changes.resolvedAt = incident.resolvedAt ?? new Date();
  }

  incident = await Incident.findOneAndUpdate(
    { _id: incidentId, status: previousStatus, recordStatus: { $ne: RECORD_STATUS.ARCHIVED } },
    { $set: changes }, { new: true, runValidators: true },
  );
  if (!incident) throw new AppError('Incident status changed. Refresh and retry.', 409);

  await appendEvent({
    incidentId: incident._id,
    eventType: INCIDENT_EVENT_TYPE.STATUS_CHANGED,
    actorId,
    previousValue: { status: previousStatus },
    newValue: { status },
    note: note ?? null,
  });

  emitToIncidentOwner(incident);
  await notifyIncidentStatus(incident, status, actorId);
  return enrichIncidentPublicJson(incident);
}

async function notifyIncidentStatus(incident, status, actorId) {
  const statusLabels = {
    [INCIDENT_STATUS.UNDER_REVIEW]: 'under review',
    [INCIDENT_STATUS.VERIFIED]: 'verified',
    [INCIDENT_STATUS.DISPATCHED]: 'response dispatched',
    [INCIDENT_STATUS.RESPONDING]: 'responders are en route',
    [INCIDENT_STATUS.ON_SCENE]: 'responders are on scene',
    [INCIDENT_STATUS.CONTAINED]: 'fire contained',
    [INCIDENT_STATUS.RESOLVED]: 'resolved',
    [INCIDENT_STATUS.CLOSED]: 'closed',
    [INCIDENT_STATUS.REJECTED]: 'rejected',
  };
  if (statusLabels[status]) {
    const payload = { type: status, title: 'Incident update', message: `Incident ${incident.incidentCode}: ${statusLabels[status]}.`, incidentId: incident._id };
    await notifyReportOwner(payload, incident.reportedBy).catch(() => {});
    if ([INCIDENT_STATUS.DISPATCHED, INCIDENT_STATUS.RESPONDING, INCIDENT_STATUS.ON_SCENE, INCIDENT_STATUS.CONTAINED, INCIDENT_STATUS.RESOLVED, INCIDENT_STATUS.CLOSED, INCIDENT_STATUS.REJECTED].includes(status)) {
      await notifyOfficials(payload, actorId).catch(() => {});
    }
    if ([INCIDENT_STATUS.RESPONDING, INCIDENT_STATUS.ON_SCENE, INCIDENT_STATUS.CONTAINED, INCIDENT_STATUS.RESOLVED].includes(status)) {
      const active = await Assignment.find({ incident: incident._id, status: { $in: ACTIVE_ASSIGNMENT_STATUSES } }).select('responders');
      await notifyResponders(payload, active.flatMap((assignment) => assignment.responders)).catch(() => {});
    }
  }

}

export async function departAssignment(assignmentId, user) {
  if (!isResponder(user.role)) throw new AppError('Insufficient permissions', 403);
  const assignmentFilter = {
    _id: assignmentId, responders: user._id,
    recordStatus: { $ne: RECORD_STATUS.ARCHIVED },
  };
  const initial = await Assignment.findOne({ ...assignmentFilter, status: { $in: ACTIVE_ASSIGNMENT_STATUSES } });
  if (!initial) throw new AppError('Active assignment not available', 403);
  const activeIncident = {
    _id: initial.incident,
    status: { $in: [INCIDENT_STATUS.DISPATCHED, INCIDENT_STATUS.RESPONDING, INCIDENT_STATUS.ON_SCENE, INCIDENT_STATUS.CONTAINED] },
    recordStatus: { $ne: RECORD_STATUS.ARCHIVED },
  };
  const existingIncident = await Incident.findOne(activeIncident);
  if (!existingIncident) throw new AppError('Incident no longer accepts departures', 409);
  const departedAt = new Date();
  const departed = await Assignment.findOneAndUpdate(
    { ...assignmentFilter, status: { $in: [ASSIGNMENT_STATUS.ASSIGNED, ASSIGNMENT_STATUS.ACCEPTED] } },
    { $set: { status: ASSIGNMENT_STATUS.EN_ROUTE, enRouteAt: departedAt } },
  );
  const assignment = await Assignment.findOne({ ...assignmentFilter, status: { $in: ACTIVE_ASSIGNMENT_STATUSES } });
  if (!assignment) throw new AppError('Active assignment not available', 403);
  const transitioned = assignment.status === ASSIGNMENT_STATUS.EN_ROUTE
    ? await Incident.findOneAndUpdate(
      { ...activeIncident, status: INCIDENT_STATUS.DISPATCHED },
      { $set: { status: INCIDENT_STATUS.RESPONDING } },
      { new: true },
    )
    : null;
  const incident = transitioned ?? await Incident.findOne(activeIncident);
  if (!incident) {
    if (departed) await Assignment.updateOne(
      { ...assignmentFilter, status: ASSIGNMENT_STATUS.EN_ROUTE, enRouteAt: departedAt },
      { $set: { status: departed.status, enRouteAt: departed.enRouteAt } },
    );
    throw new AppError('Incident no longer accepts departures', 409);
  }
  if (departed || transitioned) {
    await appendEvent({
      incidentId: incident._id, assignment: String(assignment._id),
      eventType: INCIDENT_EVENT_TYPE.STATUS_CHANGED, actorId: user._id,
      previousValue: { ...(transitioned ? { status: INCIDENT_STATUS.DISPATCHED } : {}), ...(departed ? { assignmentStatus: departed.status } : {}) },
      newValue: { ...(transitioned ? { status: INCIDENT_STATUS.RESPONDING } : {}), ...(departed ? { assignmentStatus: ASSIGNMENT_STATUS.EN_ROUTE } : {}) },
      note: 'Response team started navigation',
    });
    const participants = await Assignment.find({ incident: incident._id, status: { $in: ACTIVE_ASSIGNMENT_STATUSES } }).select('responders');
    emitDeparture(incident, assignment, participants.flatMap((row) => row.responders));
  }
  if (transitioned) await notifyIncidentStatus(incident, INCIDENT_STATUS.RESPONDING, user._id);
  return { assignment: assignment.toPublicJSON(), incident: await enrichIncidentPublicJson(incident) };
}

export async function generateIncidentCode() {
  const year = new Date().getFullYear();
  const prefix = `FW69-${year}-`;
  const latest = await Incident.findOne({ incidentCode: new RegExp(`^${prefix}`) })
    .sort({ incidentCode: -1 })
    .select('incidentCode')
    .lean();

  let seq = 1;
  if (latest?.incidentCode) {
    const tail = latest.incidentCode.slice(prefix.length);
    const parsed = Number.parseInt(tail, 10);
    if (Number.isFinite(parsed)) {
      seq = parsed + 1;
    }
  }

  return `${prefix}${String(seq).padStart(4, '0')}`;
}

async function releaseTeamsAfterAssignmentCancel(teamIds) {
  await Promise.all(
    teamIds.map(async (teamId) => {
      const team = await Team.findById(teamId);
      if (!team) return;
      const otherActive = await getActiveAssignmentForTeam(team._id);
      if (!otherActive) {
        team.availability = TEAM_AVAILABILITY.AVAILABLE;
        await team.save();
      }
    }),
  );
}

export async function archiveIncidentById(id, actorId) {
  const incident = await Incident.findById(id);
  if (!incident) throw new AppError('Incident not found', 404);
  if (incident.recordStatus === RECORD_STATUS.ARCHIVED) {
    throw new AppError('Incident is already archived', 400);
  }

  const activeAssignments = await Assignment.find({
    incident: incident._id,
    status: { $in: ACTIVE_ASSIGNMENT_STATUSES },
    recordStatus: { $ne: RECORD_STATUS.ARCHIVED },
  });

  const teamIds = [...new Set(activeAssignments.map((a) => a.team.toString()))];

  await Promise.all(
    activeAssignments.map(async (assignment) => {
      assignment.status = ASSIGNMENT_STATUS.CANCELLED;
      await assignment.save();
    }),
  );

  await releaseTeamsAfterAssignmentCancel(teamIds);

  incident.currentAssignment = null;
  incident.dispatchFailed = false;
  markRecordArchived(incident, actorId);
  await incident.save();

  emitToIncidentOwner(incident);
  return { id: incident._id.toString(), archived: true };
}

export async function restoreIncidentById(id) {
  const incident = await Incident.findById(id);
  if (!incident) throw new AppError('Incident not found', 404);
  if (incident.recordStatus !== RECORD_STATUS.ARCHIVED) {
    throw new AppError('Incident is not archived', 400);
  }
  markRecordRestored(incident);
  await incident.save();
  emitToIncidentOwner(incident);
  return enrichIncidentPublicJson(incident);
}
