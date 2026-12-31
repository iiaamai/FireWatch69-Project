import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { runInNewContext } from 'node:vm';

const source = readFileSync(new URL('../public/firebase-messaging-sw.js', import.meta.url), 'utf8');

function fixture() {
  const displays = [];
  const opened = [];
  const listeners = {};
  let background;
  const self = {
    FIREWATCH_FIREBASE_CONFIG: { appId: 'synthetic' },
    registration: { showNotification: (...args) => { displays.push(args); return Promise.resolve(); } },
    location: { origin: 'https://firewatch.example' },
    clients: { matchAll: async () => [], openWindow: async (url) => opened.push(url) },
    addEventListener: (name, cb) => { listeners[name] = cb; },
  };
  const firebase = { initializeApp() {}, messaging: () => ({ onBackgroundMessage: (cb) => { background = cb; } }) };
  runInNewContext(source, { self, firebase, importScripts() {}, URL, encodeURIComponent });
  async function click(data) {
    let pending;
    listeners.notificationclick({ notification: { data, close() {} }, waitUntil: (promise) => { pending = promise; } });
    await pending;
  }
  return { displays, opened, click, background };
}

test('data-only push displays once and opens the matching same-origin incident', async () => {
  const f = fixture();
  await f.background({ data: { incidentId: 'id/with spaces', notificationId: 'note1' } });
  assert.equal(f.displays.length, 1);
  assert.equal(f.displays[0][1].tag, 'note1');
  await f.click(f.displays[0][1].data);
  assert.equal(f.opened[0], 'https://firewatch.example/incidents?id=id%2Fwith%20spaces');
});

test('Firebase auto-displayed legacy messages do not display twice', async () => {
  const f = fixture();
  await f.background({ notification: { title: 'Legacy' }, data: { incidentId: 'a' } });
  assert.equal(f.displays.length, 0);
});

test('non-incident messages open the inbox and external click targets are rejected', async () => {
  const f = fixture();
  await f.background({ data: { notificationId: 'note2' } });
  await f.click(f.displays[0][1].data);
  await f.click({ url: 'https://other.example/' });
  assert.deepEqual(f.opened, ['https://firewatch.example/notifications', 'https://firewatch.example/notifications']);
});