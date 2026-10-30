import { AppError } from '../utils/AppError.js';
import { RECORD_STATUS } from '../constants/archive.js';
import {
  assertNotArchivedRecord,
  markRecordArchived,
  markRecordRestored,
} from '../utils/recordArchive.js';
import { Assignment } from '../models/Assignment.js';
import { IncidentEvent } from '../models/IncidentEvent.js';
import { ActivityLog } from '../models/ActivityLog.js';
import { Notification } from '../models/Notification.js';

async function archiveById(Model, id, actorId, notFoundLabel) {
  const doc = await Model.findById(id);
  if (!doc) throw new AppError(`${notFoundLabel} not found`, 404);
  if (doc.recordStatus === RECORD_STATUS.ARCHIVED) {
    throw new AppError(`${notFoundLabel} is already archived`, 400);
  }
  markRecordArchived(doc, actorId);
  await doc.save();
  return doc;
}

async function restoreById(Model, id, notFoundLabel) {
  const doc = await Model.findById(id);
  if (!doc) throw new AppError(`${notFoundLabel} not found`, 404);
  if (doc.recordStatus !== RECORD_STATUS.ARCHIVED) {
    throw new AppError(`${notFoundLabel} is not archived`, 400);
  }
  markRecordRestored(doc);
  await doc.save();
  return doc;
}

export async function archiveAssignmentById(id, actorId) {
  const row = await archiveById(Assignment, id, actorId, 'Assignment');
  return row.toPublicJSON();
}

export async function restoreAssignmentById(id) {
  const row = await restoreById(Assignment, id, 'Assignment');
  return row.toPublicJSON();
}

export async function archiveIncidentEventById(id, actorId) {
  const row = await archiveById(IncidentEvent, id, actorId, 'Incident event');
  return row.toPublicJSON();
}

export async function restoreIncidentEventById(id) {
  const row = await restoreById(IncidentEvent, id, 'Incident event');
  return row.toPublicJSON();
}

export async function archiveActivityLogById(id, actorId) {
  const row = await archiveById(ActivityLog, id, actorId, 'Activity log');
  return row.toPublicJSON();
}

export async function restoreActivityLogById(id) {
  const row = await restoreById(ActivityLog, id, 'Activity log');
  return row.toPublicJSON();
}

export async function archiveNotificationById(id, actorId) {
  const row = await archiveById(Notification, id, actorId, 'Notification');
  return row.toPublicJSON();
}

export async function restoreNotificationById(id) {
  const row = await restoreById(Notification, id, 'Notification');
  return row.toPublicJSON();
}

export { assertNotArchivedRecord };
