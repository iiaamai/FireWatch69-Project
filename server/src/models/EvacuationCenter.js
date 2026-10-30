import mongoose from 'mongoose';
import { EVACUATION_AVAILABILITY_VALUES } from '../constants/evacuation.js';
import { archiveSchemaFields } from './archiveFields.js';

const pointSchema = new mongoose.Schema(
  {
    type: { type: String, enum: ['Point'], required: true, default: 'Point' },
    coordinates: {
      type: [Number],
      required: true,
    },
  },
  { _id: false },
);

const evacuationCenterSchema = new mongoose.Schema(
  {
    centerName: { type: String, required: true, trim: true },
    location: { type: pointSchema, required: true },
    addressText: { type: String, trim: true, default: '' },
    capacity: { type: Number, min: 0, default: 0 },
    currentOccupancy: { type: Number, min: 0, default: 0 },
    availabilityStatus: {
      type: String,
      enum: EVACUATION_AVAILABILITY_VALUES,
      default: 'unknown',
    },
    contactDetails: {
      name: { type: String, trim: true, default: '' },
      phone: { type: String, trim: true, default: '' },
    },
    photos: { type: [String], default: [] },
    facilities: { type: [String], default: [] },
    lastVerifiedAt: { type: Date, default: null },
    createdBy: { type: mongoose.Schema.Types.ObjectId, ref: 'User', default: null },
    ...archiveSchemaFields(),
  },
  { timestamps: true },
);

evacuationCenterSchema.index({ location: '2dsphere' });
evacuationCenterSchema.index({ availabilityStatus: 1, centerName: 1 });

evacuationCenterSchema.methods.toPublicJSON = function toPublicJSON() {
  return {
    id: this._id.toString(),
    centerName: this.centerName,
    location: this.location,
    addressText: this.addressText ?? '',
    capacity: this.capacity ?? 0,
    currentOccupancy: this.currentOccupancy ?? 0,
    availabilityStatus: this.availabilityStatus,
    contactDetails: this.contactDetails ?? { name: '', phone: '' },
    photos: this.photos ?? [],
    facilities: this.facilities ?? [],
    lastVerifiedAt: this.lastVerifiedAt ? this.lastVerifiedAt.toISOString() : null,
    recordStatus: this.recordStatus,
    archivedAt: this.archivedAt ? this.archivedAt.toISOString() : null,
    createdBy: this.createdBy ? this.createdBy.toString() : null,
    createdAt: this.createdAt?.toISOString?.() ?? this.createdAt,
    updatedAt: this.updatedAt?.toISOString?.() ?? this.updatedAt,
  };
};

export const EvacuationCenter = mongoose.model('EvacuationCenter', evacuationCenterSchema);
