import { AppError } from '../utils/AppError.js';
import { EvacuationCenter } from '../models/EvacuationCenter.js';
import { parsePagination, paginationMeta } from '../utils/pagination.js';
import {
  applyRecordStatusListFilter,
  assertNotArchivedRecord,
  markRecordArchived,
  markRecordRestored,
} from '../utils/recordArchive.js';
import { RECORD_STATUS } from '../constants/archive.js';

function buildListFilter(query) {
  const filter = {};
  applyRecordStatusListFilter(filter, query);
  if (query.status) {
    filter.availabilityStatus = query.status;
  }
  const search = typeof query.search === 'string' ? query.search.trim() : '';
  if (search) {
    const escaped = search.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
    const regex = new RegExp(escaped, 'i');
    filter.$or = [{ centerName: regex }, { addressText: regex }];
  }
  return filter;
}

export async function listEvacuationCenters(query) {
  const { page, limit, skip } = parsePagination(query);
  const filter = buildListFilter(query);
  const [total, rows] = await Promise.all([
    EvacuationCenter.countDocuments(filter),
    EvacuationCenter.find(filter).sort({ centerName: 1 }).skip(skip).limit(limit),
  ]);
  return {
    centers: rows.map((row) => row.toPublicJSON()),
    meta: paginationMeta(page, limit, total),
  };
}

export async function updateEvacuationCenterById(id, payload) {
  const center = await EvacuationCenter.findById(id);
  if (!center) throw new AppError('Evacuation center not found', 404);
  assertNotArchivedRecord(center, 'Evacuation center');
  if (payload.centerName !== undefined) center.centerName = payload.centerName;
  if (payload.location !== undefined) center.location = payload.location;
  if (payload.addressText !== undefined) center.addressText = payload.addressText;
  if (payload.availabilityStatus !== undefined) {
    center.availabilityStatus = payload.availabilityStatus;
  }
  if (payload.currentOccupancy !== undefined) {
    center.currentOccupancy = payload.currentOccupancy;
  }
  if (payload.capacity !== undefined) center.capacity = payload.capacity;
  if (payload.lastVerifiedAt !== undefined) {
    center.lastVerifiedAt = new Date(payload.lastVerifiedAt);
  }
  if (payload.contactDetails !== undefined) {
    center.contactDetails = {
      name: payload.contactDetails.name ?? '',
      phone: payload.contactDetails.phone ?? '',
    };
  }
  if (payload.facilities !== undefined) center.facilities = payload.facilities;
  if (payload.photos !== undefined) center.photos = payload.photos;
  await center.save();
  return center.toPublicJSON();
}

export async function createEvacuationCenter(payload, actorId) {
  const center = await EvacuationCenter.create({
    centerName: payload.centerName,
    location: payload.location,
    addressText: payload.addressText,
    capacity: payload.capacity,
    currentOccupancy: payload.currentOccupancy ?? 0,
    availabilityStatus: payload.availabilityStatus ?? 'unknown',
    contactDetails: payload.contactDetails ?? { name: '', phone: '' },
    facilities: payload.facilities ?? [],
    photos: payload.photos ?? [],
    createdBy: actorId,
    lastVerifiedAt: payload.lastVerifiedAt ? new Date(payload.lastVerifiedAt) : new Date(),
  });
  return center.toPublicJSON();
}

export async function archiveEvacuationCenterById(id, actorId) {
  const center = await EvacuationCenter.findById(id);
  if (!center) throw new AppError('Evacuation center not found', 404);
  if (center.recordStatus === RECORD_STATUS.ARCHIVED) {
    throw new AppError('Evacuation center is already archived', 400);
  }
  markRecordArchived(center, actorId);
  await center.save();
  return { id: center._id.toString(), archived: true };
}

export async function restoreEvacuationCenterById(id) {
  const center = await EvacuationCenter.findById(id);
  if (!center) throw new AppError('Evacuation center not found', 404);
  if (center.recordStatus !== RECORD_STATUS.ARCHIVED) {
    throw new AppError('Evacuation center is not archived', 400);
  }
  markRecordRestored(center);
  await center.save();
  return center.toPublicJSON();
}

export async function deleteEvacuationCenterById(id, actorId) {
  return archiveEvacuationCenterById(id, actorId);
}
