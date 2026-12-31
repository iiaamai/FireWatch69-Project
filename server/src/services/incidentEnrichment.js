import mongoose from 'mongoose';
import { Assignment } from '../models/Assignment.js';
import { User } from '../models/User.js';
import { Team } from '../models/Team.js';
import { ASSIGNMENT_STATUS } from '../constants/teams.js';
import { RECORD_STATUS } from '../constants/archive.js';

const ACTIVE_ASSIGNMENTS = [ASSIGNMENT_STATUS.ASSIGNED, ASSIGNMENT_STATUS.ACCEPTED, ASSIGNMENT_STATUS.EN_ROUTE, ASSIGNMENT_STATUS.ON_SCENE];

function isObjectIdString(value) {
  return typeof value === 'string' && mongoose.Types.ObjectId.isValid(value) && value.length === 24;
}

function reporterIdFromDoc(row) {
  if (!row.reportedBy) return null;
  return row.reportedBy.toString();
}

export async function enrichIncidentsPublicJson(incidentDocs) {
  if (!incidentDocs.length) return [];

  const assignmentIds = [
    ...new Set(
      incidentDocs
        .map((row) => row.currentAssignment)
        .filter((id) => isObjectIdString(id)),
    ),
  ];

  const reporterIds = [
    ...new Set(incidentDocs.map(reporterIdFromDoc).filter(Boolean)),
  ];

  const [assignments, reporters] = await Promise.all([
    assignmentIds.length
      ? Assignment.find({ _id: { $in: assignmentIds } }).select('team assignedAt')
      : [],
    reporterIds.length
      ? User.find({ _id: { $in: reporterIds } }).select('fullName phoneNumber role email')
      : [],
  ]);

  const incidentIds = incidentDocs.map((row) => row._id);
  const assignmentsByIncident = await Assignment.find({ incident: { $in: incidentIds } })
    .sort({ assignedAt: -1 })
    .select('incident team assignedAt status recordStatus reinforcementRequested reinforcementNotes');

  const teamIds = [
    ...new Set([
      ...assignments.map((a) => a.team.toString()),
      ...assignmentsByIncident.map((a) => a.team.toString()),
    ]),
  ];
  const teams = teamIds.length ? await Team.find({ _id: { $in: teamIds } }).select('teamName callsign') : [];
  const teamById = new Map(teams.map((t) => [t._id.toString(), t.teamName ?? t.callsign ?? 'Team']));

  const assignmentById = new Map(
    assignments.map((a) => [a._id.toString(), a]),
  );
  const reporterById = new Map(
    reporters.map((u) => [
      u._id.toString(),
      {
        id: u._id.toString(),
        fullName: u.fullName,
        phoneNumber: u.phoneNumber ?? '',
        role: u.role,
        email: u.email,
      },
    ]),
  );

  return incidentDocs.map((row) => {
    const json = row.toPublicJSON();
    const activeAssignments = assignmentsByIncident.filter(
      (item) => item.incident.toString() === row._id.toString() && item.recordStatus !== RECORD_STATUS.ARCHIVED && ACTIVE_ASSIGNMENTS.includes(item.status),
    );
    const assignment = row.currentAssignment
      ? assignmentById.get(row.currentAssignment)
      : null;
    json.assignedTeamIds = activeAssignments.map((item) => item.team.toString());
    json.assignedTeamId = activeAssignments[0]?.team.toString() ?? (assignment ? assignment.team.toString() : null);
    json.assignments = activeAssignments.map((item) => ({
        id: item._id.toString(),
        teamId: item.team.toString(),
        teamName: teamById.get(item.team.toString()) ?? 'Response team',
        status: item.status,
        assignedAt: item.assignedAt?.toISOString() ?? null,
        reinforcementRequested: Boolean(item.reinforcementRequested),
        reinforcementNotes: item.reinforcementNotes ?? null,
      }));
    if (assignment?.assignedAt && row.reportedAt) {
      const reported = new Date(row.reportedAt).getTime();
      const assigned = new Date(assignment.assignedAt).getTime();
      if (assigned >= reported) {
        json.responseTimeMinutes = Math.max(1, Math.round((assigned - reported) / 60000));
      } else {
        json.responseTimeMinutes = null;
      }
    } else {
      json.responseTimeMinutes = null;
    }

    const reporterId = reporterIdFromDoc(row);
    json.reportedByUser = reporterId ? reporterById.get(reporterId) ?? null : null;

    const latestAssignment = activeAssignments[0] ?? assignmentsByIncident.find(
      (a) => a.incident.toString() === row._id.toString(),
    );
    json.teamName = latestAssignment ? teamById.get(latestAssignment.team.toString()) ?? null : null;

    if (row.resolvedAt && row.reportedAt) {
      const resolved = new Date(row.resolvedAt).getTime();
      const reported = new Date(row.reportedAt).getTime();
      if (resolved >= reported) {
        json.resolutionTimeMinutes = Math.max(1, Math.round((resolved - reported) / 60000));
      } else {
        json.resolutionTimeMinutes = null;
      }
    } else {
      json.resolutionTimeMinutes = null;
    }

    return json;
  });
}

export async function enrichIncidentPublicJson(incidentDoc) {
  const [json] = await enrichIncidentsPublicJson([incidentDoc]);
  return json;
}
