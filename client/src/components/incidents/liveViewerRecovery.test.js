import test from 'node:test';
import assert from 'node:assert/strict';
import { DisconnectReason } from 'livekit-client';
import { freshViewerJoinAllowed, isLiveViewAccessDenied } from './liveViewerRecovery.js';

test('permits only one fresh join after a recoverable failure', () => {
  assert.equal(freshViewerJoinAllowed(DisconnectReason.JOIN_FAILURE, false), true);
  assert.equal(freshViewerJoinAllowed(DisconnectReason.JOIN_FAILURE, true), false);
});

test('does not rejoin after a deliberate departure or server removal', () => {
  for (const name of ['CLIENT_INITIATED', 'DUPLICATE_IDENTITY', 'PARTICIPANT_REMOVED', 'ROOM_DELETED', 'ROOM_CLOSED']) {
    assert.notEqual(DisconnectReason[name], undefined, name);
    assert.equal(freshViewerJoinAllowed(DisconnectReason[name], false), false);
  }
});

test('treats access errors differently from transient server errors', () => {
  for (const code of [401, 403, 404, 409]) assert.equal(isLiveViewAccessDenied(code), true);
  assert.equal(isLiveViewAccessDenied(503), false);
});
