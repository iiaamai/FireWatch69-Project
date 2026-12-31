import { cert, getApps, initializeApp } from 'firebase-admin/app';
import { getMessaging } from 'firebase-admin/messaging';
import { PushSubscription } from '../models/PushSubscription.js';
import { getEnv } from '../config/env.js';

function messaging() {
  const { firebaseProjectId, firebaseClientEmail, firebasePrivateKey } = getEnv();
  if (!firebaseProjectId || !firebaseClientEmail || !firebasePrivateKey) return null;
  if (!getApps().length) initializeApp({ credential: cert({
    projectId: firebaseProjectId,
    clientEmail: firebaseClientEmail,
    privateKey: firebasePrivateKey.replace(/\\n/g, '\n'),
  }) });
  return getMessaging();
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

export async function sendPushForNotification(note) {
  const client = messaging();
  if (!client) return;
  const targets = await PushSubscription.find({ user: note.recipient }).select('token platform');
  if (!targets.length) return;
  const data = { notificationId: note._id.toString(), ...(note.relatedIncident ? { incidentId: note.relatedIncident.toString() } : {}) };
  // Web handles data messages itself so Firebase does not auto-display a
  // second notification. Android keeps the OS-delivered notification payload.
  const results = await Promise.allSettled(targets.map((target) => client.send(
    target.platform === 'web'
      ? { token: target.token, data }
      : { fid: target.token, notification: { title: note.title || 'FireWatch 69', body: note.body || 'You have a new notification.' }, data },
  )));
  const invalid = results.flatMap((result, index) =>
    result.status === 'rejected' && ['messaging/registration-token-not-registered', 'messaging/invalid-registration-token', 'messaging/installation-id-not-registered'].includes(result.reason?.code)
      ? [targets[index].token] : []);
  if (invalid.length) await PushSubscription.deleteMany({ token: { $in: invalid } });
}
