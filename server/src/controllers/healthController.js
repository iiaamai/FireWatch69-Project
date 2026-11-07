import mongoose from 'mongoose';
import { asyncHandler } from '../utils/asyncHandler.js';

export function getRoot(req, res) {
  res.status(200).json({
    success: true,
    data: {
      service: 'FireWatch 69 API',
      message: 'Use /api for REST endpoints. Officials web is hosted separately (e.g. Vercel).',
      health: '/api/health',
      ready: '/api/health/ready',
    },
  });
}

/** Liveness: no DB. Use for Render probes and keep-alive pings. */
export function getHealth(req, res) {
  res.status(200).json({
    success: true,
    data: { status: 'ok' },
  });
}

/** Readiness: Mongo ping only (no collection scan). */
export const getReady = asyncHandler(async (req, res) => {
  const readyState = mongoose.connection.readyState;
  if (readyState !== 1) {
    return res.status(503).json({
      success: false,
      data: { status: 'degraded', db: { readyState } },
      message: 'Database not connected',
    });
  }

  await mongoose.connection.db.admin().command({ ping: 1 });

  res.status(200).json({
    success: true,
    data: { status: 'ok', db: 'ok' },
  });
});
