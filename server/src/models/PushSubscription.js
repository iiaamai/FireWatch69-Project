import mongoose from 'mongoose';

const schema = new mongoose.Schema({
  user: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, index: true },
  token: { type: String, required: true, unique: true },
  platform: { type: String, enum: ['resident_android', 'responder_android', 'web'], required: true },
}, { timestamps: true });

schema.index({ user: 1, platform: 1 });

export const PushSubscription = mongoose.model('PushSubscription', schema);
