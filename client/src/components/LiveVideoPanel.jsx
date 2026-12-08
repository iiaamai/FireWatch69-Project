import { useEffect, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { IncidentLiveVideo } from './incidents/IncidentLiveVideo.jsx';
import { fetchActiveLiveIncidents } from '../services/incidentService.js';

export function LiveVideoPanel() {
  const navigate = useNavigate();
  const [streams, setStreams] = useState([]);
  const [selectedId, setSelectedId] = useState(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');

  useEffect(() => {
    let active = true;
    const refresh = async () => {
      try {
        const incidents = await fetchActiveLiveIncidents();
        if (!active) return;
        setStreams(incidents);
        setSelectedId((id) => incidents.some((incident) => incident.id === id) ? id : incidents[0]?.id ?? null);
        setError('');
      } catch (reason) {
        if (active) setError(reason.message || 'Unable to check live streams.');
      } finally {
        if (active) setLoading(false);
      }
    };
    refresh();
    const timer = window.setInterval(refresh, 15000);
    return () => { active = false; window.clearInterval(timer); };
  }, []);

  const selected = streams.find((incident) => incident.id === selectedId);

  return (
    <section className="panel p-4" aria-labelledby="live-video-title">
      <div className="mb-3 flex items-center justify-between gap-2">
        <h2 id="live-video-title" className="text-sm font-bold text-neutral-text">Live Incident Video</h2>
        {streams.length > 0 && <span className="rounded bg-alert-critical-bg px-2 py-0.5 text-xs font-semibold text-alert-critical-text">{streams.length} live</span>}
      </div>
      {error && <p role="alert" className="mb-2 text-xs text-alert-critical-text">{error}</p>}
      {selected ? (
        <>
          <div className="mb-2 flex items-center justify-between gap-2 text-xs">
            <span className="font-semibold text-neutral-text">{selected.incidentCode}</span>
            <button type="button" className="underline" onClick={() => navigate(`/incidents?id=${selected.id}&tab=live`)}>Open incident</button>
          </div>
          <IncidentLiveVideo key={selected.id} incidentId={selected.id} />
          {streams.length > 1 && (
            <div className="mt-3 flex flex-wrap gap-1.5" aria-label="Other live incidents">
              {streams.map((incident) => (
                <button
                  key={incident.id}
                  type="button"
                  aria-pressed={incident.id === selected.id}
                  onClick={() => setSelectedId(incident.id)}
                  className={`rounded border px-2 py-1 text-xs ${incident.id === selected.id ? 'border-neutral-active bg-neutral-active text-neutral-on-dark' : 'border-neutral-border text-neutral-text'}`}
                >
                  {incident.incidentCode}
                </button>
              ))}
            </div>
          )}
        </>
      ) : (
        <div className="flex aspect-[16/10] items-center justify-center rounded-md bg-neutral-bg p-4 text-center text-sm text-neutral-text-muted">
          {loading ? 'Checking for live SOS streams…' : error ? 'Live stream status is unavailable.' : 'No live SOS streams right now.'}
        </div>
      )}
    </section>
  );
}
