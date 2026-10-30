import mongoose from 'mongoose';
import { INCIDENT_EVENT_TYPE_VALUES } from '../constants/incidents.js';
import { archiveSchemaFields } from './archiveFields.js';

// See docs/model/incident_event.txt — append-only audit trail.
const incidentEventSchema = new mongoose.Schema(
  {
    incident: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'Incident',
      required: true,
      index: true,
    },
    assignment: {
      type: String,
      trim: true,
      default: null,
    },
    eventType: {
      type: String,
      enum: INCIDENT_EVENT_TYPE_VALUES,
      required: true,
    },
    previousValue: { type: mongoose.Schema.Types.Mixed, default: null },
    newValue: { type: mongoose.Schema.Types.Mixed, default: null },
    note: { type: String, trim: true, default: null },
    actor: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      default: null,
    },
    occurredAt: {
      type: Date,
      required: true,
      default: () => new Date(),
    },
    ...archiveSchemaFields(),
  },
  { timestamps: { createdAt: true, updatedAt: false } }
);

incidentEventSchema.index({ incident: 1, occurredAt: -1 });

incidentEventSchema.methods.toPublicJSON = function toPublicJSON() {
  return {
    id: this._id.toString(),
    incidentId: this.incident.toString(),
    assignment: this.assignment,
    eventType: this.eventType,
    previousValue: this.previousValue,
    newValue: this.newValue,
    note: this.note,
    actorId: this.actor ? this.actor.toString() : null,
    occurredAt: this.occurredAt.toISOString(),
    createdAt: this.createdAt.toISOString(),
  };
};

export const IncidentEvent = mongoose.model('IncidentEvent', incidentEventSchema);
