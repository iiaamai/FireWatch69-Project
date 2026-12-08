import { useEffect, useState } from 'react';
import { LiveKitRoom, RoomAudioRenderer, useTracks, VideoTrack } from '@livekit/components-react';
import { Track } from 'livekit-client';
import { fetchLiveViewToken } from '../../services/incidentService.js';

function CameraFeed() {
  const tracks = useTracks([Track.Source.Camera], { onlySubscribed: true });
  const reporterTrack = tracks.find((reference) => reference.participant.identity.startsWith('reporter-'));
  return (
    <div className="relative flex aspect-video items-center justify-center overflow-hidden rounded-md bg-neutral-900 text-sm text-white">
      {reporterTrack ? <VideoTrack trackRef={reporterTrack} className="h-full w-full object-contain" /> : <span>Waiting for the reporter's camera…</span>}
      <RoomAudioRenderer />
    </div>
  );
}

export function IncidentLiveVideo({ incidentId }) {
  const [access, setAccess] = useState(null);
  const [error, setError] = useState('');
  const [attempt, setAttempt] = useState(0);

  useEffect(() => {
    let active = true;
    fetchLiveViewToken(incidentId)
      .then((result) => { if (active) setAccess(result); })
      .catch((reason) => { if (active) setError(reason.message || 'Unable to open live video.'); });
    return () => { active = false; };
  }, [incidentId, attempt]);

  return (
    <section aria-label="Live incident video" className="space-y-2">
      {error ? (
        <div className="rounded-md border border-neutral-border p-4 text-sm">
          <p>{error}</p>
          <button type="button" className="mt-2 underline" onClick={() => { setError(''); setAccess(null); setAttempt((n) => n + 1); }}>Retry</button>
        </div>
      ) : access ? (
        <LiveKitRoom
          key={attempt}
          serverUrl={access.url}
          token={access.token}
          connect
          audio={false}
          video={false}
          onError={() => setError('Live video connection failed. Please retry.')}
          onDisconnected={() => setError('Live video disconnected. Please retry.')}
        >
          <CameraFeed />
        </LiveKitRoom>
      ) : (
        <div className="flex aspect-video items-center justify-center rounded-md bg-neutral-bg text-sm text-neutral-text-muted">Connecting to live video…</div>
      )}
      <p className="text-xs text-neutral-text-muted">View only. The video appears when the reporter starts streaming.</p>
    </section>
  );
}
