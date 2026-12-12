import { useCallback, useEffect, useRef, useState } from 'react';
import { LiveKitRoom, RoomAudioRenderer, useConnectionState, useTracks, VideoTrack } from '@livekit/components-react';
import { ConnectionState, DisconnectReason, RoomEvent, Track } from 'livekit-client';
import { fetchLiveViewToken } from '../../services/incidentService.js';
import { Button } from '../Button.jsx';
import { LiveIncidentVideoDialog } from './LiveIncidentVideoDialog.jsx';
import { freshViewerJoinAllowed, isLiveViewAccessDenied } from './liveViewerRecovery.js';

function CameraFeed() {
  const state = useConnectionState();
  const tracks = useTracks([Track.Source.Camera], {
    onlySubscribed: true,
    updateOnlyOn: [RoomEvent.TrackMuted, RoomEvent.TrackUnmuted],
  });
  const reporterTrack = tracks.find((reference) => (
    reference.participant.identity.startsWith('reporter-') && !reference.publication.isMuted
  ));
  const reconnecting = state === ConnectionState.Reconnecting || state === ConnectionState.SignalReconnecting;
  return (
    <div className="relative flex aspect-video items-center justify-center overflow-hidden rounded-md bg-neutral-900 text-sm text-white">
      {!reconnecting && reporterTrack ? (
        <VideoTrack trackRef={reporterTrack} className="h-full w-full object-contain" />
      ) : (
        <span role="status">{reconnecting ? 'Reconnecting live video.' : state === ConnectionState.Connected ? 'Waiting for the reporter to start live video.' : 'Connecting to live video.'}</span>
      )}
    </div>
  );
}

export function IncidentLiveVideo({ incidentId, expandable = false }) {
  return <IncidentLiveSession key={incidentId} incidentId={incidentId} expandable={expandable} />;
}

function IncidentLiveSession({ incidentId, expandable }) {
  const [access, setAccess] = useState(null);
  const [error, setError] = useState(null);
  const [attempt, setAttempt] = useState(0);
  const [expanded, setExpanded] = useState(false);
  const [rejoining, setRejoining] = useState(false);
  const currentAttempt = useRef(0);
  const retried = useRef(false);

  useEffect(() => {
    let active = true;
    fetchLiveViewToken(incidentId)
      .then((result) => { if (active) setAccess(result); })
      .catch((reason) => {
        if (active) {
          setError({
            message: reason.status === 409 ? 'Live video is unavailable for this incident.' : (reason.message || 'Unable to open live video.'),
            retry: !isLiveViewAccessDenied(reason.status),
          });
        }
      });
    return () => { active = false; };
  }, [incidentId, attempt]);

  const startFresh = useCallback((automatic) => {
    currentAttempt.current += 1;
    retried.current = automatic;
    setRejoining(automatic);
    setError(null);
    setAccess(null);
    setAttempt(currentAttempt.current);
  }, []);

  const handleDisconnect = useCallback((reason) => {
    if (attempt !== currentAttempt.current || reason === DisconnectReason.CLIENT_INITIATED) return;
    if (freshViewerJoinAllowed(reason, retried.current)) {
      startFresh(true);
    } else {
      currentAttempt.current += 1; // Ignore duplicate events and disposal of this room.
      const ended = reason === DisconnectReason.ROOM_DELETED || reason === DisconnectReason.PARTICIPANT_REMOVED;
      setError({
        message: ended ? 'Live video access has ended.' : 'Live video disconnected.',
        retry: !ended,
      });
    }
  }, [attempt, startFresh]);
  const handleConnectionError = useCallback(() => handleDisconnect(), [handleDisconnect]);

  const showVideo = (content) => {
    if (!expandable) return content;
    return expanded ? (
      <>
        <p className="py-4 text-sm text-neutral-text-muted">Live video is open in the expanded view.</p>
        <LiveIncidentVideoDialog isOpen onClose={() => setExpanded(false)}>
          {content}
        </LiveIncidentVideoDialog>
      </>
    ) : content;
  };

  return (
    <section aria-label="Live incident video" className="space-y-2">
      {expandable && (
        <div className="flex items-center justify-between gap-2">
          <h3 className="text-sm font-semibold text-neutral-text">Live Incident Video</h3>
          <Button variant="secondary" size="small" onClick={() => setExpanded(true)}>Expand</Button>
        </div>
      )}
      {error ? showVideo(
        <div className="rounded-md border border-neutral-border p-4 text-sm">
          <p role="status">{error.message}</p>
          {error.retry && <button type="button" className="mt-2 underline" onClick={() => startFresh(false)}>Retry</button>}
        </div>
      ) : access ? (
        <LiveKitRoom
          key={attempt}
          serverUrl={access.url}
          token={access.token}
          connect
          audio={false}
          video={false}
          onError={handleConnectionError}
          onDisconnected={handleDisconnect}
        >
          {showVideo(<CameraFeed />)}
          <RoomAudioRenderer />
        </LiveKitRoom>
      ) : showVideo(
        <div role="status" className="flex aspect-video items-center justify-center rounded-md bg-neutral-bg text-sm text-neutral-text-muted">{rejoining ? 'Reconnecting live video.' : 'Connecting to live video.'}</div>
      )}
      <p className="text-xs text-neutral-text-muted">View only. The video appears when the reporter starts streaming.</p>
    </section>
  );
}
