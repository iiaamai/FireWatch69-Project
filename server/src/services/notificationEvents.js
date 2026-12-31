import { User } from '../models/User.js';
import { ROLES, ACCOUNT_STATUS } from '../constants/roles.js';
import { createInAppNotification } from './notificationService.js';

export async function notifyOfficials(payload, excludeId = null) {
  const officials = await User.find({ role: { $in: [ROLES.SYSTEM_ADMIN, ROLES.BARANGAY_OFFICIAL] }, accountStatus: ACCOUNT_STATUS.ACTIVE }).select('_id');
  await Promise.all(officials.filter((user) => !excludeId || !user._id.equals(excludeId)).map((user) => createInAppNotification(payload, user._id)));
}

export async function notifyResponders(payload, ids) {
  const responders = await User.find({ _id: { $in: ids }, role: ROLES.RESPONDER, accountStatus: ACCOUNT_STATUS.ACTIVE }).select('_id');
  await Promise.all(responders.map((user) => createInAppNotification(payload, user._id)));
}

export async function notifyReportOwner(payload, ownerId) {
  if (!ownerId) return;
  const resident = await User.findOne({ _id: ownerId, role: ROLES.REGISTERED_RESIDENT, accountStatus: ACCOUNT_STATUS.ACTIVE }).select('_id');
  if (resident) await createInAppNotification(payload, resident._id);
}
