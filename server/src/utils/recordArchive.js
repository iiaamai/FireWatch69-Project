import { LIST_VIEW, RECORD_STATUS } from '../constants/archive.js';
import { ACCOUNT_STATUS } from '../constants/roles.js';
import { AppError } from './AppError.js';

export function applyRecordStatusListFilter(filter, query) {
  const view = query.view ?? LIST_VIEW.ACTIVE;
  if (view === LIST_VIEW.ARCHIVED) {
    filter.recordStatus = RECORD_STATUS.ARCHIVED;
    return filter;
  }
  if (view === LIST_VIEW.ALL) {
    return filter;
  }
  filter.recordStatus = { $ne: RECORD_STATUS.ARCHIVED };
  return filter;
}

export function applyUserArchiveListFilter(filter, query) {
  const view = query.view ?? LIST_VIEW.ACTIVE;
  if (view === LIST_VIEW.ARCHIVED) {
    filter.accountStatus = ACCOUNT_STATUS.ARCHIVED;
    return filter;
  }
  if (view === LIST_VIEW.ALL) {
    return filter;
  }
  filter.accountStatus = { $ne: ACCOUNT_STATUS.ARCHIVED };
  return filter;
}

export function markRecordArchived(doc, actorId, reason) {
  doc.recordStatus = RECORD_STATUS.ARCHIVED;
  doc.archivedAt = new Date();
  doc.archivedBy = actorId ?? null;
  if (reason !== undefined && reason !== null) {
    doc.archiveReason = reason;
  }
}

export function markRecordRestored(doc) {
  doc.recordStatus = RECORD_STATUS.ACTIVE;
  doc.archivedAt = null;
  doc.archivedBy = null;
  doc.archiveReason = null;
}

export function assertNotArchivedRecord(doc, label = 'Record') {
  if (doc?.recordStatus === RECORD_STATUS.ARCHIVED) {
    throw new AppError(`${label} is archived`, 410);
  }
}
