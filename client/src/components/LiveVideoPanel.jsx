import { useEffect, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { IncidentLiveVideo } from './incidents/IncidentLiveVideo.jsx';
import { fetchActiveLiveIncidents } from '../services/incidentService.js';
import { Button } from './Button.jsx';

export function LiveVideoPanel() {
  const navigate = useNavigate();
  const [streams, setStreams] = useState([]);
  const [selectedId, setSelectedId] = useState(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState('');
  const [expanded, setExpanded] = useState(false);
  const [incidentSearch, setIncidentSearch] = useState('');
  const [searchError, setSearchError] = useState('');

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

  useEffect(() => {
    if (!expanded) return undefined;
    const onKeyDown = (event) => {
      if (event.key === 'Escape') setExpanded(false);
    };
    document.addEventListener('keydown', onKeyDown);
    return () => document.removeEventListener('keydown', onKeyDown);
  }, [expanded]);

  const selected = streams.find((incident) => incident.id === selectedId);
  const selectedIndex = streams.findIndex((incident) => incident.id === selectedId);
  const moveStream = (step) => {
    if (streams.length < 2) return;
    const nextIndex = (selectedIndex + step + streams.length) % streams.length;
    setSelectedId(streams[nextIndex].id);
  };

  const searchStream = (event) => {
    event.preventDefault();
    const query = incidentSearch.trim().toLowerCase();
    const match = streams.find((incident) => incident.incidentCode?.toLowerCase() === query)
      ?? streams.find((incident) => incident.incidentCode?.toLowerCase().includes(query));
    if (!query || !match) {
      setSearchError('No live incident matches that incident ID.');
      return;
    }
    setSelectedId(match.id);
    setSearchError('');
  };

  const streamContent = (inModal) => selected ? (
    <>
      <div className="mb-2 flex items-center justify-between gap-2 text-xs">
        <span className="font-semibold text-neutral-text">{selected.incidentCode}</span>
        <button type="button" className="underline" onClick={() => navigate(`/incidents?id=${selected.id}&tab=overview`)}>Open incident</button>
      </div>
      <IncidentLiveVideo key={selected.id} incidentId={selected.id} />
      {streams.length > 1 && (
        <div className="mt-3 flex items-center justify-between gap-2" aria-label="Live stream navigation">
          <Button variant="secondary" size="small" onClick={() => moveStream(-1)} aria-label="Previous live incident">← Previous</Button>
          <span className="text-xs text-neutral-text-muted" aria-live="polite">{selectedIndex + 1} of {streams.length}</span>
          <Button variant="secondary" size="small" onClick={() => moveStream(1)} aria-label="Next live incident">Next →</Button>
        </div>
      )}
      {!inModal && streams.length > 1 && (
        <div className="mt-3 flex flex-wrap gap-1.5" aria-label="Other live incidents">
          {streams.map((incident) => (
            <button key={incident.id} type="button" aria-pressed={incident.id === selected.id}
              onClick={() => setSelectedId(incident.id)}
              className={`rounded border px-2 py-1 text-xs ${incident.id === selected.id ? 'border-neutral-active bg-neutral-active text-neutral-on-dark' : 'border-neutral-border text-neutral-text'}`}>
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
  );

  return (
    <section className="panel p-4" aria-labelledby="live-video-title">
      <div className="mb-3 flex items-center justify-between gap-2">
        <h2 id="live-video-title" className="text-sm font-bold text-neutral-text">Live Incident Video</h2>
        <div className="flex items-center gap-2">
          {streams.length > 0 && <span className="rounded bg-alert-critical-bg px-2 py-0.5 text-xs font-semibold text-alert-critical-text">{streams.length} live</span>}
          <Button variant="secondary" size="small" onClick={() => setExpanded(true)}>Expand</Button>
        </div>
      </div>
      {error && <p role="alert" className="mb-2 text-xs text-alert-critical-text">{error}</p>}
      <div className={expanded ? 'fixed inset-0 z-50 flex items-center justify-center p-4' : ''}>
        {expanded && <button type="button" className="absolute inset-0 bg-black/40" aria-label="Close live video" onClick={() => setExpanded(false)} />}
        <div role={expanded ? 'dialog' : undefined} aria-modal={expanded ? 'true' : undefined}
          aria-label={expanded ? 'Live Incident Video' : undefined}
          className={expanded ? 'relative z-10 flex max-h-[90vh] w-full max-w-5xl flex-col overflow-hidden rounded-lg border border-neutral-border bg-neutral-surface shadow-lg' : ''}>
          {expanded && <div className="border-b border-neutral-border px-5 py-4 text-base font-bold text-neutral-text">Live Incident Video</div>}
          {expanded && (
            <button type="button" onClick={() => setExpanded(false)} className="absolute right-3 top-3 rounded-md p-1.5 text-neutral-text-muted hover:bg-neutral-bg" aria-label="Close">
              <span aria-hidden="true">×</span>
            </button>
          )}
          <div className={expanded ? 'min-h-0 flex-1 overflow-y-auto px-5 py-4' : ''}>
            {expanded && (
              <>
                <form onSubmit={searchStream} className="mb-4 flex gap-2">
                  <input type="search" value={incidentSearch} onChange={(event) => { setIncidentSearch(event.target.value); setSearchError(''); }}
                    placeholder="Search incident ID" aria-label="Search live incident by ID"
                    className="min-w-0 flex-1 rounded-md border border-neutral-border bg-neutral-surface px-3 py-2 text-sm text-neutral-text" />
                  <Button type="submit" variant="secondary">Search</Button>
                </form>
                {searchError && <p role="alert" className="mb-3 text-sm text-alert-critical-text">{searchError}</p>}
              </>
            )}
            <div key="selected-live-stream">{streamContent(expanded)}</div>
          </div>
        </div>
      </div>
    </section>
  );
}
