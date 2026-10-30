import mongoose from 'mongoose';
import { archiveSchemaFields } from './archiveFields.js';

const notificationSchema = new mongoose.Schema(
  {
    recipient: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'User',
      required: true,
      index: true,
    },
    type: { type: String, required: true, trim: true },
    title: { type: String, required: true, trim: true },
    body: { type: String, required: true, trim: true },
    relatedIncident: {
      type: mongoose.Schema.Types.ObjectId,
      ref: 'Incident',
      default: null,
    },
    severity: { type: String, trim: true, default: 'info' },
    readAt: { type: Date, default: null },
    channels: { type: [String], default: ['in_app'] },
    deliveryStatus: { type: String, trim: true, default: 'sent' },
    ...archiveSchemaFields(),
  },
  { timestamps: true },
);

notificationSchema.index({ recipient: 1, createdAt: -1 });
notificationSchema.index({ recipient: 1, readAt: 1 });

notificationSchema.methods.toPublicJSON = function toPublicJSON() {
  return {
    id: this._id.toString(),
    recipient: this.recipient.toString(),
    type: this.type,
    title: this.title,
    body: this.body,
    relatedIncident: this.relatedIncident ? this.relatedIncident.toString() : null,
    severity: this.severity ?? 'info',
    readAt: this.readAt ? this.readAt.toISOString() : null,
    channels: this.channels ?? ['in_app'],
    deliveryStatus: this.deliveryStatus,
    createdAt: this.createdAt?.toISOString?.() ?? this.createdAt,
    updatedAt: this.updatedAt?.toISOString?.() ?? this.updatedAt,
  };
};

export const Notification = mongoose.model('Notification', notificationSchema);
