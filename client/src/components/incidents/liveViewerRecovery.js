import { DisconnectReason } from 'livekit-client';

export function freshViewerJoinAllowed(reason, alreadyRetried) {
  if (alreadyRetried) return false;
  return ![
    DisconnectReason.CLIENT_INITIATED,
    DisconnectReason.DUPLICATE_IDENTITY,
    DisconnectReason.PARTICIPANT_REMOVED,
    DisconnectReason.ROOM_DELETED,
    DisconnectReason.ROOM_CLOSED,
  ].includes(reason);
}

export function isLiveViewAccessDenied(status) {
  return [401, 403, 404, 409].includes(status);
}
