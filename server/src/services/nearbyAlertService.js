import { ResidentAlertPresence } from '../models/ResidentAlertPresence.js';
import { User } from '../models/User.js';
import { ROLES, ACCOUNT_STATUS } from '../constants/roles.js';
import { createInAppNotification } from './notificationService.js';
import { AppError } from '../utils/AppError.js';

const MAX_AGE_MS = 45_000;
const RADIUS_METERS = 1000;

export function distanceMeters([lonA, latA], [lonB, latB]) {
  const radians = Math.PI / 180;
  const dLat = (latB - latA) * radians;
  const dLon = (lonB - lonA) * radians;
  const a = Math.sin(dLat / 2) ** 2 + Math.cos(latA * radians) * Math.cos(latB * radians) * Math.sin(dLon / 2) ** 2;
  return 6371000 * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
}

export async function updateResidentAlertPresence(user, { enabled, longitude, latitude, accuracyMeters }) {
  if (user.role !== ROLES.REGISTERED_RESIDENT || user.accountStatus !== ACCOUNT_STATUS.ACTIVE) throw new AppError('Resident account required', 403);
  if (!enabled) return removeResidentAlertPresence(user);
  if (!Number.isFinite(longitude) || !Number.isFinite(latitude) || !Number.isFinite(accuracyMeters)) throw new AppError('A fresh device location is required', 422);
  if (accuracyMeters > 100) throw new AppError('A more accurate location is required for nearby alerts', 422);
  await ResidentAlertPresence.findOneAndUpdate({ user: user._id }, {
    $set: { location: { type: 'Point', coordinates: [longitude, latitude] }, expiresAt: new Date(Date.now() + MAX_AGE_MS) },
  }, { upsert: true, runValidators: true });
}

export async function removeResidentAlertPresence(user) {
  await ResidentAlertPresence.deleteOne({ user: user._id });
}

export async function notifyNearbyResidents(incident) {
  if (!incident.location?.coordinates || ['closed', 'rejected', 'resolved'].includes(incident.status)) return;
  const recent = await ResidentAlertPresence.find({ expiresAt: { $gt: new Date() } }).select('user location');
  const ids = recent.filter((entry) =>
    entry.user.toString() !== incident.reportedBy?.toString() &&
    distanceMeters(entry.location.coordinates, incident.location.coordinates) <= RADIUS_METERS,
  ).map((entry) => entry.user);
  if (!ids.length) return;
  const active = await User.find({ _id: { $in: ids }, role: ROLES.REGISTERED_RESIDENT, accountStatus: ACCOUNT_STATUS.ACTIVE }).select('_id');
  await Promise.all(active.map((resident) => createInAppNotification({
    type: 'new_incident', title: 'Fire reported nearby',
    message: 'An active fire has been reported within 1 km of your current location.',
    incidentId: incident._id, severity: incident.severity,
  }, resident._id)));
}
