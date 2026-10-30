import { getClientEnv } from '../config/env.js';

let pendingCount = 0;
const subscribers = new Set();

function notify() {
  subscribers.forEach((listener) => {
    listener(pendingCount);
  });
}

function trackingEnabled() {
  return !getClientEnv().useMock;
}

export function beginApiLoading() {
  if (!trackingEnabled()) return;
  pendingCount += 1;
  notify();
}

export function endApiLoading() {
  if (!trackingEnabled()) return;
  pendingCount = Math.max(0, pendingCount - 1);
  notify();
}

export function subscribeApiLoading(listener) {
  subscribers.add(listener);
  listener(pendingCount);
  return () => {
    subscribers.delete(listener);
  };
}

export function getApiLoadingCount() {
  return pendingCount;
}
