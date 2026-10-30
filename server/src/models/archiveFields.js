import mongoose from 'mongoose';
import { RECORD_STATUS, RECORD_STATUS_VALUES } from '../constants/archive.js';

export function archiveSchemaFields() {
  return {
    recordStatus: {
      type: String,
      enum: RECORD_STATUS_VALUES,
      default: RECORD_STATUS.ACTIVE,
      index: true,
    },
    archivedAt: { type: Date, default: null },
    archivedBy: { type: mongoose.Schema.Types.ObjectId, ref: 'User', default: null },
    archiveReason: { type: String, trim: true, default: null },
  };
}
