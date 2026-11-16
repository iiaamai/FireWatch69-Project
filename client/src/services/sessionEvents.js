const listeners = new Set();

export function onSessionExpired(handler) {
  listeners.add(handler);
  return () => listeners.delete(handler);
}

export function emitSessionExpired() {
  listeners.forEach((handler) => {
    try {
      handler();
    } catch {
      /* ignore listener errors */
    }
  });
}