import mongoose from 'mongoose';
import { archiveSchemaFields } from './archiveFields.js';

const activityLogSchema = new mongoose.Schema(
  {
    actor: { type: mongoose.Schema.Types.ObjectId, ref: 'User', default: null },
    action: { type: String, required: true, trim: true },
    entityType: { type: String, required: true, trim: true },
    entityId: { type: String, required: true, trim: true },
    summary: { type: String, required: true, trim: true },
    requestId: { type: String, trim: true, default: null },
    occurredAt: { type: Date, required: true },
    metadata: { type: mongoose.Schema.Types.Mixed, default: null },
    ...archiveSchemaFields(),
  },
  { timestamps: true },
);

activityLogSchema.index({ occurredAt: -1 });
activityLogSchema.index({ entityType: 1, entityId: 1 });

activityLogSchema.methods.toPublicJSON = function toPublicJSON() {
  return {
    id: this._id.toString(),
    actor: this.actor ? this.actor.toString() : null,
    action: this.action,
    entityType: this.entityType,
    entityId: this.entityId,
    summary: this.summary,
    requestId: this.requestId,
    occurredAt: this.occurredAt.toISOString(),
    metadata: this.metadata,
    createdAt: this.createdAt?.toISOString?.() ?? this.createdAt,
  };
};

export const ActivityLog = mongoose.model('ActivityLog', activityLogSchema);
