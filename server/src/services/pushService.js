import { cert, getApps, initializeApp } from 'firebase-admin/app';
import { getMessaging } from 'firebase-admin/messaging';
import { PushSubscription } from '../models/PushSubscription.js';
import { getEnv } from '../config/env.js';

let lastConfigurationWarning;
function configurationWarning(reason) {
  if (getEnv().isTest || lastConfigurationWarning === reason) return;
  lastConfigurationWarning = reason;
  console.warn('[push] Firebase unavailable:', reason);
}

function messaging() {
  const { firebaseProjectId, firebaseClientEmail, firebasePrivateKey } = getEnv();
  const missing = [
    ['FIREBASE_PROJECT_ID', firebaseProjectId],
    ['FIREBASE_CLIENT_EMAIL', firebaseClientEmail],
    ['FIREBASE_PRIVATE_KEY', firebasePrivateKey],
  ].filter(([, value]) => !value?.trim()).map(([name]) => name);
  if (missing.length) {
    configurationWarning(`missing ${missing.join(', ')}`);
    return null;
  }
  try {
    const app = getApps().find((candidate) => candidate.name === '[DEFAULT]') ??
      initializeApp({ projectId: firebaseProjectId, credential: cert({
        projectId: firebaseProjectId,
        clientEmail: firebaseClientEmail,
        privateKey: firebasePrivateKey.replace(/\\n/g, '\n'),
      }) });
    if (app.options.projectId !== firebaseProjectId) {
      configurationWarning('configured project does not match initialized Firebase app');
      return null;
    }
    lastConfigurationWarning = undefined;
    return getMessaging(app);
  } catch {
    configurationWarning('invalid Firebase credential configuration');
    return null;
  }
}

export async function registerPushTarget(userId, token, platform) {
  // A Firebase installation can move between signed-in accounts on the same
  // device. The authenticated owner of the current installation claims it.
  await PushSubscription.findOneAndUpdate(
    { token },
    { $set: { user: userId, platform } },
    { upsert: true, runValidators: true, setDefaultsOnInsert: true },
  );
}

export async function unregisterPushTarget(userId, token) {
  await PushSubscription.deleteOne({ user: userId, token });
}

export async function sendPushForNotification(note, client = messaging()) {
  if (!client) return;
  const targets = await PushSubscription.find({ user: note.recipient }).select('token platform');
  if (!targets.length) return;
  const data = { notificationId: note._id.toString(), ...(note.relatedIncident ? { incidentId: note.relatedIncident.toString() } : {}) };
  // Web displays its own notification. Android FCM handles OS delivery in the
  // background; the foreground channel uses the same stable notification tag.
  const results = await Promise.allSettled(targets.map((target) => Promise.resolve().then(() => client.send(
    target.platform === 'web'
      ? { token: target.token, data }
      : {
        fid: target.token,
        notification: { title: note.title || 'FireWatch 69', body: note.body || 'You have a new notification.' },
        android: {
          priority: 'high',
          notification: { channelId: 'firewatch_alerts', tag: data.notificationId },
        },
        data,
      },
  ))));
  const invalid = results.flatMap((result, index) =>
    result.status === 'rejected' && ['messaging/registration-token-not-registered', 'messaging/invalid-registration-token', 'messaging/installation-id-not-registered'].includes(result.reason?.code)
      ? [targets[index].token] : []);
  // Do not log target IDs, notification contents, or the original FCM error
  // message; only a safe code is required to diagnose deployment issues.
  if (!getEnv().isTest) {
    const rejected = results.filter((result) => result.status === 'rejected');
    if (rejected.length) console.warn('[push] FCM delivery failed:', {
      failed: rejected.length,
      codes: [...new Set(rejected.map(({ reason }) =>
        typeof reason?.code === 'string' && /^messaging\/[a-z-]+$/.test(reason.code) ? reason.code : 'unknown',
      ))],
    });
  }
  if (invalid.length) await PushSubscription.deleteMany({ token: { $in: invalid } });
}
