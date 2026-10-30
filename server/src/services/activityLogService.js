import { ActivityLog } from '../models/ActivityLog.js';
import { User } from '../models/User.js';
import { Incident } from '../models/Incident.js';
import { parsePagination, paginationMeta } from '../utils/pagination.js';
import { applyRecordStatusListFilter } from '../utils/recordArchive.js';

const MODULE_TO_ENTITY = {
  Incidents: 'Incident',
  Responders: 'Assignment',
  Evacuation: 'EvacuationCenter',
  Users: 'User',
  Teams: 'Team',
  Auth: 'Auth',
  Reports: 'Report',
  History: 'Incident',
};

function buildListFilter(query) {
  const filter = {};
  applyRecordStatusListFilter(filter, query);
  const search = typeof query.search === 'string' ? query.search.trim() : '';
  if (search) {
    const escaped = search.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
    const regex = new RegExp(escaped, 'i');
    filter.$or = [{ action: regex }, { summary: regex }, { entityId: regex }];
  }
  if (query.action && query.action !== 'all') {
    filter.action = query.action;
  }
  if (query.module && query.module !== 'all') {
    const entityType =
      query.module === 'History' ? 'Incident' : MODULE_TO_ENTITY[query.module] ?? query.module;
    filter.entityType = entityType;
  }
  if (query.date) {
    const start = new Date(`${query.date}T00:00:00.000Z`);
    const end = new Date(`${query.date}T23:59:59.999Z`);
    filter.occurredAt = { $gte: start, $lte: end };
  }
  return filter;
}

export async function createActivityLog(payload, actorId) {
  const entityType = MODULE_TO_ENTITY[payload.module] ?? payload.module;
  let entityId = payload.entityId?.trim() || payload.incidentId?.trim() || 'general';
  if ((payload.module === 'Incidents' || payload.module === 'History') && payload.incidentId) {
    entityId = payload.incidentId;
  }
  const row = await ActivityLog.create({
    actor: actorId,
    action: payload.action,
    entityType,
    entityId,
    summary: payload.description,
    occurredAt: new Date(),
  });
  return row.toPublicJSON();
}

export async function listActivityLogs(query) {
  const { page, limit, skip } = parsePagination(query);
  let filter = buildListFilter(query);

  if (query.user && query.user !== 'all') {
    const user = await User.findOne({ fullName: query.user }).select('_id');
    if (!user) {
      return { logs: [], meta: paginationMeta(page, limit, 0) };
    }
    filter = { ...filter, actor: user._id };
  }

  const [total, rows] = await Promise.all([
    ActivityLog.countDocuments(filter),
    ActivityLog.find(filter).sort({ occurredAt: -1 }).skip(skip).limit(limit),
  ]);

  const actorIds = [...new Set(rows.map((r) => r.actor?.toString()).filter(Boolean))];
  const incidentIds = rows
    .filter((r) => r.entityType === 'Incident')
    .map((r) => r.entityId)
    .filter((id) => id?.length === 24);

  const [actors, incidents] = await Promise.all([
    actorIds.length ? User.find({ _id: { $in: actorIds } }).select('fullName') : [],
    incidentIds.length ? Incident.find({ _id: { $in: incidentIds } }).select('incidentCode') : [],
  ]);

  const actorMap = new Map(actors.map((u) => [u._id.toString(), u.fullName]));
  const incidentMap = new Map(incidents.map((i) => [i._id.toString(), i.incidentCode]));

  const logs = rows.map((row) => {
    const json = row.toPublicJSON();
    json.actorName = row.actor ? actorMap.get(row.actor.toString()) ?? 'System' : 'System';
    if (row.entityType === 'Incident') {
      json.incidentCode = incidentMap.get(row.entityId) ?? null;
    }
    return json;
  });

  return {
    logs,
    meta: paginationMeta(page, limit, total),
  };
}
