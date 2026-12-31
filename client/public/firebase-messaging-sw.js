importScripts('/firebase-config.js');
if (self.FIREWATCH_FIREBASE_CONFIG?.appId) {
  importScripts('https://www.gstatic.com/firebasejs/13.5.1/firebase-app-compat.js');
  importScripts('https://www.gstatic.com/firebasejs/13.5.1/firebase-messaging-compat.js');
  firebase.initializeApp(self.FIREWATCH_FIREBASE_CONFIG);
  const messaging = firebase.messaging();
  messaging.onBackgroundMessage((payload) => {
    // Older server versions may still include a notification payload. Firebase
    // already displays those; only data-only messages need a custom display.
    if (payload.notification) return;
    const incidentId = payload.data?.incidentId;
    const options = {
      body: payload.notification?.body || 'You have a new FireWatch update.',
      icon: '/favicon.ico',
      data: { incidentId, url: incidentId ? `/incidents?id=${encodeURIComponent(incidentId)}` : '/notifications' },
      tag: payload.data?.notificationId || 'firewatch-update',
    };
    return self.registration.showNotification('FireWatch 69', options);
  });
  self.addEventListener('notificationclick', (event) => {
    // Firebase owns click handling for its auto-displayed notifications.
    if (!event.notification.data?.url) return;
    event.notification.close();
    const target = new URL(event.notification.data.url, self.location.origin);
    const destination = target.origin === self.location.origin ? target.toString() : new URL('/notifications', self.location.origin).toString();
    event.waitUntil(self.clients.matchAll({ type: 'window', includeUncontrolled: true }).then((clients) => {
      const existing = clients.find((client) => new URL(client.url).origin === self.location.origin);
      if (existing) return existing.navigate(destination).then(() => existing.focus());
      return self.clients.openWindow(destination);
    }));
  });
}
