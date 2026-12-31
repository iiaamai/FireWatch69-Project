import mongoose from 'mongoose';

const schema = new mongoose.Schema({
  user: { type: mongoose.Schema.Types.ObjectId, ref: 'User', required: true, unique: true },
  location: { type: { type: String, enum: ['Point'], default: 'Point' }, coordinates: { type: [Number], required: true } },
  expiresAt: { type: Date, required: true, index: { expires: 0 } },
}, { timestamps: true });

export const ResidentAlertPresence = mongoose.model('ResidentAlertPresence', schema);
