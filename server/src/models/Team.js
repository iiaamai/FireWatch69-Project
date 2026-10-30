import mongoose from 'mongoose';
import { TEAM_AVAILABILITY_VALUES } from '../constants/teams.js';
import { archiveSchemaFields } from './archiveFields.js';

const pointSchema = new mongoose.Schema(
  {
    type: { type: String, enum: ['Point'], required: true, default: 'Point' },
    coordinates: { type: [Number], required: true },
  },
  { _id: false }
);

const teamSchema = new mongoose.Schema(
  {
    teamName: { type: String, required: true, trim: true },
    teamCode: { type: String, trim: true, default: '' },
    department: { type: String, trim: true, default: '' },
    leader: { type: mongoose.Schema.Types.ObjectId, ref: 'User', default: null },
    members: [{ type: mongoose.Schema.Types.ObjectId, ref: 'User' }],
    availability: {
      type: String,
      enum: TEAM_AVAILABILITY_VALUES,
      default: 'available',
    },
    stationLocation: { type: pointSchema, default: null },
    contactPhone: { type: String, trim: true, default: '' },
    vehicleLabel: { type: String, trim: true, default: '' },
    createdBy: { type: mongoose.Schema.Types.ObjectId, ref: 'User', default: null },
    ...archiveSchemaFields(),
  },
  { timestamps: true }
);

teamSchema.index({ teamName: 1 });
teamSchema.index({ availability: 1 });

teamSchema.methods.toPublicJSON = function toPublicJSON() {
  return {
    id: this._id.toString(),
    teamName: this.teamName,
    teamCode: this.teamCode,
    department: this.department,
    leader: this.leader ? this.leader.toString() : null,
    members: (this.members ?? []).map((m) => m.toString()),
    availability: this.availability,
    stationLocation: this.stationLocation,
    contactPhone: this.contactPhone,
    vehicleLabel: this.vehicleLabel,
    recordStatus: this.recordStatus,
    archivedAt: this.archivedAt ? this.archivedAt.toISOString() : null,
    createdAt: this.createdAt?.toISOString?.() ?? this.createdAt,
    updatedAt: this.updatedAt?.toISOString?.() ?? this.updatedAt,
  };
};

export const Team = mongoose.model('Team', teamSchema);
