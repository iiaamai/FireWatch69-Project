import { AppError } from '../utils/AppError.js';
import { Notification } from '../models/Notification.js';
import { parsePagination, paginationMeta } from '../utils/pagination.js';
import { applyRecordStatusListFilter } from '../utils/recordArchive.js';
import { sendPushForNotification } from './pushService.js';

const FILTER_GROUPS = {
  incidents: ['new_incident', 'verified', 'status_changed', 'contained', 'resolved'],
  responders: ['dispatched', 'accepted', 'arrived', 'route_changed', 'gps_update', 'reinforcement_requested', 'reinforcement_assigned', 'reinforcement_reviewed', 'reinforcement_declined'],
  evacuation: ['center_status'],
};

function buildListFilter(query, recipientId) {
  const filter = { recipient: recipientId };
  applyRecordStatusListFilter(filter, query);
  const f = query.filter ?? 'all';
  if (f === 'unread') {
    filter.readAt = null;
  } else if (f !== 'all' && FILTER_GROUPS[f]) {
    filter.type = { $in: FILTER_GROUPS[f] };
  }
  return filter;
}

export async function listNotificationsForUser(query, recipientId) {
  const { page, limit, skip } = parsePagination(query);
  const filter = buildListFilter(query, recipientId);
  const [total, rows] = await Promise.all([
    Notification.countDocuments(filter),
    Notification.find(filter).sort({ createdAt: -1 }).skip(skip).limit(limit),
  ]);
  return {
    notifications: rows.map((row) => row.toPublicJSON()),
    meta: paginationMeta(page, limit, total),
  };
}

export async function markNotificationRead(id, recipientId) {
  const note = await Notification.findOne({ _id: id, recipient: recipientId });
  if (!note) throw new AppError('Notification not found', 404);
  if (!note.readAt) {
    note.readAt = new Date();
    await note.save();
  }
  return note.toPublicJSON();
}

export async function markAllNotificationsRead(recipientId) {
  const result = await Notification.updateMany(
    { recipient: recipientId, readAt: null },
    { $set: { readAt: new Date() } },
  );
  return { updated: result.modifiedCount ?? 0 };
}

export async function createNotificationForUser(payload, recipientId) {
  const note = await Notification.create({
    recipient: recipientId,
    type: payload.type,
    title: payload.title,
    body: payload.message,
    relatedIncident: payload.incidentId || null,
    severity: payload.severity ?? 'info',
    readAt: null,
  });
  // Delivery is best effort; the persisted in-app record is authoritative.
  void sendPushForNotification(note).catch(() => {});
  return note.toPublicJSON();
}

export async function createInAppNotification(payload, recipientId) {
  const note = await Notification.create({
    recipient: recipientId,
    type: payload.type,
    title: payload.title,
    body: payload.message,
    relatedIncident: payload.incidentId || null,
    severity: payload.severity ?? 'info',
    readAt: null,
  });
  // Domain events create one in-app record per recipient; push delivery is
  // best effort and must not delay the incident or assignment operation.
  void sendPushForNotification(note).catch(() => {});
  return note.toPublicJSON();
}
