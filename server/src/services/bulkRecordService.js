import { AppError } from '../utils/AppError.js';
import { RECORD_STATUS } from '../constants/archive.js';
import { ACCOUNT_STATUS } from '../constants/roles.js';
import { Incident } from '../models/Incident.js';
import { IncidentEvent } from '../models/IncidentEvent.js';
import { Assignment } from '../models/Assignment.js';
import { Notification } from '../models/Notification.js';
import { Team } from '../models/Team.js';
import { EvacuationCenter } from '../models/EvacuationCenter.js';
import { User } from '../models/User.js';
import { RefreshToken } from '../models/RefreshToken.js';
import { ActivityLog } from '../models/ActivityLog.js';
import { archiveIncidentById } from './incidentService.js';
import { archiveTeamById } from './teamService.js';
import { archiveEvacuationCenterById } from './evacuationCenterService.js';
import { archiveUserById } from './userService.js';

const entities = {
  incidents: { Model: Incident, archive: archiveIncidentById, archived: (doc) => doc.recordStatus === RECORD_STATUS.ARCHIVED },
  teams: { Model: Team, archive: archiveTeamById, archived: (doc) => doc.recordStatus === RECORD_STATUS.ARCHIVED },
  centers: { Model: EvacuationCenter, archive: archiveEvacuationCenterById, archived: (doc) => doc.recordStatus === RECORD_STATUS.ARCHIVED },
  users: { Model: User, archive: archiveUserById, archived: (doc) => doc.accountStatus === ACCOUNT_STATUS.ARCHIVED },
};

async function purgeRelated(entity, ids) {
  if (entity === 'incidents') {
    await Promise.all([
      IncidentEvent.deleteMany({ incident: { $in: ids } }),
      Assignment.deleteMany({ incident: { $in: ids } }),
      Notification.deleteMany({ relatedIncident: { $in: ids } }),
    ]);
  }
  if (entity === 'teams') {
    const assignments = await Assignment.find({ team: { $in: ids } }).select('_id');
    const assignmentIds = assignments.map((row) => String(row._id));
    await Assignment.deleteMany({ team: { $in: ids } });
    await Incident.updateMany({ currentAssignment: { $in: assignmentIds } }, { $set: { currentAssignment: null } });
  }
  if (entity === 'users') {
    await Promise.all([
      RefreshToken.deleteMany({ userId: { $in: ids } }),
      Notification.deleteMany({ recipient: { $in: ids } }),
      Incident.updateMany({ reportedBy: { $in: ids } }, { $set: { reportedBy: null } }),
      IncidentEvent.updateMany({ actor: { $in: ids } }, { $set: { actor: null } }),
      Assignment.updateMany({ assignedBy: { $in: ids } }, { $set: { assignedBy: null } }),
      Assignment.updateMany({ responders: { $in: ids } }, { $pull: { responders: { $in: ids } } }),
      Team.updateMany({ leader: { $in: ids } }, { $set: { leader: null } }),
      Team.updateMany({ members: { $in: ids } }, { $pull: { members: { $in: ids } } }),
      Team.updateMany({ createdBy: { $in: ids } }, { $set: { createdBy: null } }),
      EvacuationCenter.updateMany({ createdBy: { $in: ids } }, { $set: { createdBy: null } }),
      ActivityLog.updateMany({ actor: { $in: ids } }, { $set: { actor: null } }),
    ]);
  }
}

export async function bulkRecords({ entity, action, ids, actorId }) {
  const config = entities[entity];
  if (!config) throw new AppError('Unsupported record type', 400);

  if (action === 'archive') {
    const succeeded = [];
    const failed = [];
    for (const id of ids) {
      try {
        await config.archive(id, actorId);
        succeeded.push(id);
      } catch (error) {
        failed.push({ id, message: error.message || 'Archive failed' });
      }
    }
    return { succeeded, failed };
  }

  const docs = await config.Model.find({ _id: { $in: ids } });
  if (docs.length !== ids.length) throw new AppError('One or more records no longer exist', 404);
  if (docs.some((doc) => !config.archived(doc))) {
    throw new AppError('Only archived records can be permanently deleted', 409);
  }
  await purgeRelated(entity, ids);
  await config.Model.deleteMany({ _id: { $in: ids } });
  await ActivityLog.create({
    actor: actorId,
    action: 'purged',
    entityType: entity,
    entityId: ids.join(','),
    summary: `Permanently deleted ${ids.length} archived ${entity}`,
    occurredAt: new Date(),
    metadata: { ids },
  });
  return { succeeded: ids, failed: [] };
}
