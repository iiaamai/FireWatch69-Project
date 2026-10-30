import mongoose from 'mongoose';
import {
  INCIDENT_SEVERITY_VALUES,
  INCIDENT_STATUS_VALUES,
  REPORT_SOURCE_VALUES,
} from '../constants/incidents.js';
import { archiveSchemaFields } from './archiveFields.js';

const pointSchema = new mongoose.Schema(
  {
    type: { type: String, enum: ['Point'], required: true, default: 'Point' },
    coordinates: {
      type: [Number],
      required: true,
      validate: {
        validator(coords) {
          return (
            Array.isArray(coords) &&
            coords.length === 2 &&
            coords[0] >= -180 &&
            coords[0] <= 180 &&
            coords[1] >= -90 &&
            coords[1] <= 90
          );
        },
        message: 'coordinates must be [longitude, latitude]',
      },
    },
  },
  { _id: false }
);

const reporterGuestSchema = new mongoose.Schema(
  {
    name: { type: String, trim: true, required: true },
    phone: { type: String, trim: true },
    label: { type: String, trim: true },
  },
  { _id: false }
);

const impactSchema = new mongoose.Schema(
  {
    structuresAffected: { type: Number, min: 0, default: 0 },
    familiesAffected: { type: Number, min: 0, default: 0 },
  },
  { _id: false }
);

// See docs/model/incident.txt
const incidentSchema = new mongoose.Schema(
  {
    incidentCode: {
      type: String,
      required: true,
      trim: true,
      unique: true,
    },
    reportSource: {
      type: String,
      enum: REPORT_SOURCE_VALUES,
      required: true,
    },
    reportedBy: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      default: null,
    },
    incidentType: {
      type: String,
      required: true,
      trim: true,
    },
    description: {
      type: String,
      required: true,
      trim: true,
    },
    severity: {
      type: String,
      enum: INCIDENT_SEVERITY_VALUES,
      required: true,
    },
    status: {
      type: String,
      enum: INCIDENT_STATUS_VALUES,
      required: true,
      default: 'submitted',
    },
    location: {
      type: pointSchema,
      required: true,
    },
    addressText: { type: String, trim: true },
    landmark: { type: String, trim: true },
    peopleAffectedCount: { type: Number, min: 0, default: 0 },
    impact: { type: impactSchema, default: () => ({}) },
    media: { type: [mongoose.Schema.Types.Mixed], default: [] },
    currentAssignment: { type: String, trim: true, default: null },
    dispatchFailed: { type: Boolean, default: false },
    reporterGuest: { type: reporterGuestSchema, default: null },
    reportedAt: { type: Date, required: true },
    resolvedAt: { type: Date, default: null },
    rejectionReason: { type: String, trim: true, default: null },
    ...archiveSchemaFields(),
  },
  { timestamps: true }
);

incidentSchema.index({ location: '2dsphere' });
incidentSchema.index({ status: 1, severity: 1, reportedAt: -1 });

incidentSchema.methods.toPublicJSON = function toPublicJSON() {
  return {
    id: this._id.toString(),
    incidentCode: this.incidentCode,
    reportSource: this.reportSource,
    reportedBy: this.reportedBy ? this.reportedBy.toString() : null,
    incidentType: this.incidentType,
    description: this.description,
    severity: this.severity,
    status: this.status,
    location: this.location,
    addressText: this.addressText ?? '',
    landmark: this.landmark ?? '',
    peopleAffectedCount: this.peopleAffectedCount ?? 0,
    impact: this.impact ?? { structuresAffected: 0, familiesAffected: 0 },
    media: this.media ?? [],
    currentAssignment: this.currentAssignment,
    dispatchFailed: Boolean(this.dispatchFailed),
    reporterGuest: this.reporterGuest,
    reportedAt: this.reportedAt?.toISOString?.() ?? this.reportedAt,
    resolvedAt: this.resolvedAt ? this.resolvedAt.toISOString() : null,
    rejectionReason: this.rejectionReason,
    recordStatus: this.recordStatus,
    archivedAt: this.archivedAt ? this.archivedAt.toISOString() : null,
    createdAt: this.createdAt?.toISOString?.() ?? this.createdAt,
    updatedAt: this.updatedAt?.toISOString?.() ?? this.updatedAt,
  };
};

export const Incident = mongoose.model('Incident', incidentSchema);
