import { useEffect, useState } from 'react';
import { LiveKitRoom, RoomAudioRenderer, useTracks, VideoTrack } from '@livekit/components-react';
import { Track } from 'livekit-client';
import { fetchLiveViewToken } from '../../services/incidentService.js';
import { Button } from '../Button.jsx';
import { LiveIncidentVideoDialog } from './LiveIncidentVideoDialog.jsx';

function CameraFeed() {
  const tracks = useTracks([Track.Source.Camera], { onlySubscribed: true });
  const reporterTrack = tracks.find((reference) => reference.participant.identity.startsWith('reporter-'));
  return (
    <div className="relative flex aspect-video items-center justify-center overflow-hidden rounded-md bg-neutral-900 text-sm text-white">
      {reporterTrack ? <VideoTrack trackRef={reporterTrack} className="h-full w-full object-contain" /> : <span>Waiting for the reporter's camera.</span>}
    </div>
  );
}

export function IncidentLiveVideo({ incidentId, expandable = false }) {
  const [access, setAccess] = useState(null);
  const [error, setError] = useState('');
  const [attempt, setAttempt] = useState(0);
  const [expanded, setExpanded] = useState(false);

  useEffect(() => {
    let active = true;
    fetchLiveViewToken(incidentId)
      .then((result) => { if (active) setAccess(result); })
      .catch((reason) => { if (active) setError(reason.message || 'Unable to open live video.'); });
    return () => { active = false; };
  }, [incidentId, attempt]);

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
          {showVideo(<CameraFeed />)}
          <RoomAudioRenderer />
        </LiveKitRoom>
      ) : showVideo(
        <div className="flex aspect-video items-center justify-center rounded-md bg-neutral-bg text-sm text-neutral-text-muted">Connecting to live video.</div>
      )}
      <p className="text-xs text-neutral-text-muted">View only. The video appears when the reporter starts streaming.</p>
    </section>
  );
}
