import { initializeApp, getApps } from 'firebase/app';
import { getMessaging, getToken, deleteToken, isSupported, onMessage } from 'firebase/messaging';
import { apiFetch } from './httpClient.js';

let activeToken = null;
let unsubscribe = null;
let pendingRegistration = null;
let disabling = false;

export async function enableWebPush() {
  return registerWebPush(true);
}

// Restore the foreground listener only for a previously enabled browser,
// without triggering a permission prompt on sign-in or reload.
export async function restoreWebPush() {
  if (!window.localStorage.getItem('firewatch_push_token') || !('Notification' in window) || Notification.permission !== 'granted') return false;
  if (activeToken) return true;
  return registerWebPush(false);
}

function registerWebPush(requestPermission) {
  if (disabling) return Promise.resolve(false);
  if (pendingRegistration) return pendingRegistration;
  pendingRegistration = performRegistration(requestPermission).finally(() => { pendingRegistration = null; });
  return pendingRegistration;
}

async function performRegistration(requestPermission) {
  const config = {
    apiKey: import.meta.env.VITE_FIREBASE_API_KEY,
    authDomain: import.meta.env.VITE_FIREBASE_AUTH_DOMAIN,
    projectId: import.meta.env.VITE_FIREBASE_PROJECT_ID,
    appId: import.meta.env.VITE_FIREBASE_APP_ID,
    messagingSenderId: import.meta.env.VITE_FIREBASE_MESSAGING_SENDER_ID,
  };
  const vapidKey = import.meta.env.VITE_FIREBASE_VAPID_KEY;
  if (Object.values(config).some((value) => !value) || !vapidKey) throw new Error('Browser push is not configured yet.');
  if (!(await isSupported()) || !('serviceWorker' in navigator)) throw new Error('Browser push is unavailable here.');
  const permission = requestPermission ? await Notification.requestPermission() : Notification.permission;
  if (permission !== 'granted') throw new Error('Notification permission was not granted.');
  if (disabling) return false;
  const app = getApps()[0] ?? initializeApp(config);
  const worker = await navigator.serviceWorker.register('/firebase-messaging-sw.js');
  const messaging = getMessaging(app);
  const token = await getToken(messaging, { vapidKey, serviceWorkerRegistration: worker });
  if (!token) throw new Error('The browser could not register for notifications.');
  if (disabling) {
    await deleteToken(messaging);
    return false;
  }
  await apiFetch('/notifications/push-target', { method: 'POST', body: JSON.stringify({ token, platform: 'web' }), showLoading: false });
  activeToken = token;
  window.localStorage.setItem('firewatch_push_token', token);
  unsubscribe?.();
  unsubscribe = onMessage(messaging, (payload) => {
    if (disabling) return;
    window.dispatchEvent(new Event('firewatch:push'));
    const incidentId = payload.data?.incidentId;
    if (Notification.permission === 'granted') {
      void worker.showNotification(payload.notification?.title || 'FireWatch 69', {
        body: payload.notification?.body || 'You have a new update.',
        icon: '/favicon.ico',
        data: { url: incidentId ? `/incidents?id=${encodeURIComponent(incidentId)}` : '/notifications' },
        tag: payload.data?.notificationId || 'firewatch-update',
      }).catch(() => {});
    }
  });
  return true;
}

export async function disableWebPush() {
  if (disabling) return;
  disabling = true;
  try {
    await pendingRegistration?.catch(() => {});
    await removeWebPush();
  } finally {
    disabling = false;
  }
}

async function removeWebPush() {
  unsubscribe?.();
  unsubscribe = null;
  const token = activeToken ?? window.localStorage.getItem('firewatch_push_token');
  activeToken = null;
  window.localStorage.removeItem('firewatch_push_token');
  if (!token) return;
  try {
    await apiFetch('/notifications/push-target/remove', { method: 'POST', body: JSON.stringify({ token }), showLoading: false });
  } finally {
    if (getApps().length && await isSupported()) await deleteToken(getMessaging(getApps()[0]));
  }
}
