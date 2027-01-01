import mongoose from 'mongoose';

const responderLocationSchema = new mongoose.Schema({
  incident: { type: mongoose.Schema.Types.ObjectId, ref: 'Incident', required: true },
  assignment: { type: mongoose.Schema.Types.ObjectId, ref: 'Assignment', required: true },
  team: { type: mongoose.Schema.Types.ObjectId, ref: 'Team', required: true },
  responder: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true },
  location: { type: { type: String, enum: ['Point'], required: true }, coordinates: { type: [Number], required: true } },
  accuracyMeters: { type: Number, min: 0, required: true },
  capturedAt: { type: Date, required: true },
  uploadStartedAt: Date,
  receivedAt: { type: Date, required: true, default: Date.now },
  route: {
    coordinates: { type: [[Number]], default: undefined },
    distanceMeters: { type: Number, default: null },
    durationSeconds: { type: Number, default: null },
    updatedAt: { type: Date, default: null },
    originCapturedAt: { type: Date, default: null },
  },
}, { timestamps: true });

responderLocationSchema.index({ assignment: 1, responder: 1 }, { unique: true });
responderLocationSchema.index({ incident: 1, receivedAt: -1 });

responderLocationSchema.methods.toAuthorizedJSON = function toAuthorizedJSON() {
  return {
    trackingId: this._id.toString(),
    responderId: this.responder?._id?.toString() ?? this.responder.toString(),
    assignmentId: this.assignment?._id?.toString() ?? this.assignment.toString(),
    teamId: this.team?._id?.toString() ?? this.team.toString(),
    incidentId: this.incident?._id?.toString() ?? this.incident.toString(),
    coordinates: [...this.location.coordinates],
    accuracyMeters: this.accuracyMeters,
    capturedAt: this.capturedAt.toISOString(),
    uploadStartedAt: this.uploadStartedAt?.toISOString() ?? null,
    receivedAt: this.receivedAt.toISOString(),
    route: this.route?.updatedAt ? {
      coordinates: this.route.coordinates,
      distanceMeters: this.route.distanceMeters,
      durationSeconds: this.route.durationSeconds,
      updatedAt: this.route.updatedAt.toISOString(),
    } : null,
  };
};

export const ResponderLocation = mongoose.model('ResponderLocation', responderLocationSchema);
