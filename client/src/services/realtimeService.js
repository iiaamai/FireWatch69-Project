import { io } from 'socket.io-client';
import { getClientEnv } from '../config/env.js';
import { getStoredToken } from './tokenStorage.js';
import { refreshSession } from './authSession.js';
import { emitSessionExpired } from './sessionEvents.js';

export function connectIncidentUpdates(handlers) {
  const { apiUrl } = getClientEnv();
  const socket = io(apiUrl.replace(/\/api\/?$/, ''), {
    autoConnect: false,
    auth: (callback) => callback({ token: getStoredToken() }),
  });
  let retryingAuth = false;
  let authRetried = false;
  let stopped = false;

  socket.on('incident:created', handlers.onCreated);
  socket.on('incident:updated', handlers.onUpdated);
  if (handlers.onTracking) socket.on('tracking:update', handlers.onTracking);
  if (handlers.onTrackingInvalidated) socket.on('tracking:invalidate', handlers.onTrackingInvalidated);
  socket.on('connect', () => {
    authRetried = false;
    handlers.onConnectionChange(true);
  });
  socket.on('disconnect', (reason) => {
    handlers.onConnectionChange(false);
    if (!stopped && reason === 'io server disconnect') socket.connect();
  });
  socket.on('connect_error', async (error) => {
    handlers.onConnectionChange(false);
    if (retryingAuth || authRetried || stopped || !/session|token|auth/i.test(error.message)) return;
    retryingAuth = true;
    authRetried = true;
    try {
      await refreshSession();
      if (!stopped) socket.connect();
    } catch {
      emitSessionExpired();
    } finally {
      retryingAuth = false;
    }
  });
  socket.connect();
  return () => {
    stopped = true;
    socket.disconnect();
  };
}
