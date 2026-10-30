import mongoose from 'mongoose';
import { ASSIGNMENT_STATUS_VALUES } from '../constants/teams.js';
import { archiveSchemaFields } from './archiveFields.js';

const assignmentSchema = new mongoose.Schema(
  {
    incident: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'Incident',
      required: true,
      index: true,
    },
    team: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'Team',
      required: true,
      index: true,
    },
    assignedBy: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      default: null,
    },
    responders: [{ type: mongoose.Schema.Types.ObjectId, ref: 'User' }],
    status: {
      type: String,
      enum: ASSIGNMENT_STATUS_VALUES,
      default: 'assigned',
    },
    assignedAt: { type: Date, default: () => new Date() },
    acceptedAt: { type: Date, default: null },
    enRouteAt: { type: Date, default: null },
    arrivedAt: { type: Date, default: null },
    completedAt: { type: Date, default: null },
    reinforcementRequested: { type: Boolean, default: false },
    reinforcementNotes: { type: String, trim: true, default: null },
    ...archiveSchemaFields(),
  },
  { timestamps: true }
);

assignmentSchema.index({ team: 1, status: 1 });
assignmentSchema.index({ incident: 1, status: 1 });

assignmentSchema.methods.toPublicJSON = function toPublicJSON() {
  return {
    id: this._id.toString(),
    incidentId: this.incident.toString(),
    teamId: this.team.toString(),
    assignedBy: this.assignedBy ? this.assignedBy.toString() : null,
    responderIds: (this.responders ?? []).map((id) => id.toString()),
    status: this.status,
    assignedAt: this.assignedAt.toISOString(),
    acceptedAt: this.acceptedAt ? this.acceptedAt.toISOString() : null,
    enRouteAt: this.enRouteAt ? this.enRouteAt.toISOString() : null,
    arrivedAt: this.arrivedAt ? this.arrivedAt.toISOString() : null,
    completedAt: this.completedAt ? this.completedAt.toISOString() : null,
    reinforcementRequested: Boolean(this.reinforcementRequested),
    reinforcementNotes: this.reinforcementNotes,
    createdAt: this.createdAt.toISOString(),
    updatedAt: this.updatedAt.toISOString(),
  };
};

export const Assignment = mongoose.model('Assignment', assignmentSchema);
