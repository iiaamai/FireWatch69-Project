import { useEffect, useMemo, useState } from 'react';
import { useScreenInit } from '../useScreenInit.js';
import { useNavigate, useSearchParams } from 'react-router-dom';
import { ExternalLinkIcon, InfoIcon, SatelliteIcon, CameraIcon, XIcon } from 'lucide-react';
import { IncidentMap } from '../components/map/IncidentMap.jsx';
import { StatusPill } from '../components/StatusPill.jsx';
import { Button } from '../components/Button.jsx';
import { NotificationItem } from '../components/NotificationItem.jsx';
import { TeamDetailsDrawer } from '../components/responders/TeamDetailsDrawer.jsx';
import { useAppData } from '../contexts/AppDataContext.jsx';
import { isActiveIncident, severityMeta, teamStatusMeta } from '../utils/status.js';
import { nearestStreet } from '../utils/geo.js';
import { formatTime, timeAgo } from '../utils/time.js';
import { TABLE_PAGE_SIZE } from '../constants/pagination.js';
import { slicePage } from '../utils/clientPagination.js';
import { TablePagination } from '../components/TablePagination.jsx';
import { useListQueryParams, parsePageParam } from '../hooks/useListQueryParams.js';
import { ResetFiltersButton, listFilterResetPatch } from '../components/ResetFiltersButton.jsx';
import { fetchActiveResponderLocations } from '../services/trackingService.js';
import { isResponderLocationStale, mergeTrackingRow, remainingResponseLine, responderMarkerKey, selectResponderLocations } from '../components/map/responderMapData.js';
import { connectIncidentUpdates } from '../services/realtimeService.js';

const feedTypes = ['dispatched', 'accepted', 'arrived', 'route_changed', 'gps_update', 'status_changed', 'contained', 'resolved'];

const RESPONDER_LIST_QUERY = {
  page: { key: 'page', default: 1, parse: parsePageParam },
  filter: { key: 'teamStatus', default: 'all' },
};

export function TrackResponders() {
  const navigate = useNavigate();
  const [searchParams, setSearchParams] = useSearchParams();
  const [listParams, setListParams] = useListQueryParams(RESPONDER_LIST_QUERY);
  const { page: listPage, filter } = listParams;
  const { teams, incidents, notifications, markRead, useMockData } = useAppData();
  const [detailsOpen, setDetailsOpen] = useState(false);
  const [liveLocations, setLiveLocations] = useState([]);
  const [trackingError, setTrackingError] = useState('');
  const [trackingClock, setTrackingClock] = useState(0);
  const [trackingConnected, setTrackingConnected] = useState(false);
  const [routeSelection, setRouteSelection] = useState(null);
  const screenInit = useScreenInit();

  useEffect(() => {
    if (screenInit.teamId && !searchParams.get('team') && !searchParams.get('incident')) {
      setSearchParams(
        (prev) => {
          const next = new URLSearchParams(prev);
          next.set('team', screenInit.teamId);
          return next;
        },
        { replace: true },
      );
    }
    // Magic Pattern canvas deep-link; apply once on mount.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  useEffect(() => {
    if (useMockData) return undefined;
    let disposed = false;
    let busy = false;
    let queued = false;
    let connected = false;
    let tick = 0;
    const rowsByKey = new Map();
    const publish = () => {
      setLiveLocations([...rowsByKey.values()]);
      setTrackingClock(Date.now());
    };
    const refresh = async () => {
      if (disposed) return;
      if (busy) { queued = true; return; }
      busy = true;
      const changed = new Set();
      recordChanges = changed;
      try {
        const rows = await fetchActiveResponderLocations();
        if (disposed) return;
        const incoming = new Set();
        for (const row of rows) {
          const key = responderMarkerKey(row);
          if (!key) continue;
          incoming.add(key);
          rowsByKey.set(key, mergeTrackingRow(rowsByKey.get(key), row));
        }
        for (const key of rowsByKey.keys()) {
          if (!incoming.has(key) && !changed.has(key)) rowsByKey.delete(key);
        }
        publish();
        setTrackingError('');
      } catch (error) {
        if (!disposed) {
          if ([401, 403].includes(error.status ?? error.statusCode)) {
            rowsByKey.clear();
            publish();
          }
          setTrackingError('Live responder locations are temporarily unavailable.');
        }
      } finally {
        recordChanges = null;
        busy = false;
        if (queued) { queued = false; refresh(); }
      }
    };
    let recordChanges;
    const disconnect = connectIncidentUpdates({
      onCreated: refresh,
      onUpdated: refresh,
      onTrackingInvalidated: refresh,
      onConnectionChange: (online) => {
        if (disposed) return;
        connected = online;
        setTrackingConnected(online);
        if (online) refresh();
      },
      onTracking: ({ row } = {}) => {
        if (disposed) return;
        const key = responderMarkerKey(row);
        if (!key) return;
        recordChanges?.add(key);
        rowsByKey.set(key, mergeTrackingRow(rowsByKey.get(key), row));
        setTrackingError('');
        publish();
      },
    });
    refresh();
    const timer = window.setInterval(() => {
      setTrackingClock(Date.now());
      tick++;
      if (tick % (connected ? 15 : 3) === 0) refresh();
    }, 2000);
    return () => { disposed = true; disconnect(); window.clearInterval(timer); };
  }, [useMockData]);

  const selectedTeamId = searchParams.get('team');
  const incidentParam = searchParams.get('incident');
  const selected = teams.find((t) => t.id === selectedTeamId) ?? null;
  const authorizedLocations = useMemo(() => selectResponderLocations(liveLocations, incidents), [liveLocations, incidents]);
  const selectedLocations = selectResponderLocations(authorizedLocations, [], { teamId: selectedTeamId, incidentId: incidentParam });
  const selectedResponderId = searchParams.get('responder');
  const selectedResponderLocations = selectedTeamId || incidentParam || selectedResponderId
    ? selectedLocations.filter((row) => !selectedResponderId || row.responderId === selectedResponderId)
    : [];
  const routeScope = JSON.stringify([selectedTeamId, incidentParam, selectedResponderId]);
  const selectedRouteRow = (routeSelection?.scope === routeScope &&
    selectedResponderLocations.find((row) => responderMarkerKey(row) === routeSelection.key && row.route?.updatedAt)) ||
    selectedResponderLocations.filter((row) => row.route?.updatedAt)
      .sort((left, right) => responderMarkerKey(left).localeCompare(responderMarkerKey(right)))[0];
  const routeKey = selectedRouteRow ? responderMarkerKey(selectedRouteRow) : null;
  if (routeSelection?.scope !== routeScope || routeSelection?.key !== routeKey) {
    setRouteSelection({ scope: routeScope, key: routeKey });
  }
  const selectedRoute = selectedRouteRow?.route;
  const remainingLine = remainingResponseLine(selectedRoute);
  const assigned = incidents.find((i) => i.id === selected?.assignedIncidentId);
  const incidentFocus = incidents.find((i) => i.id === incidentParam);
  const active = incidents.filter((i) => isActiveIncident(i.status));
  const feed = useMemo(() => notifications.filter((n) => feedTypes.includes(n.type)).slice(0, 12), [notifications]);
  const gpsFeed = useMemo(
    () =>
      [...teams]
        .filter((t) => t.status !== 'unavailable' && t.lastGps)
        .sort((a, b) => String(b.lastGps).localeCompare(String(a.lastGps)))
        .slice(0, 4),
    [teams],
  );

  const focusIncident = incidentFocus ?? assigned;
  const focus = focusIncident?.coordinates ? { coordinates: focusIncident.coordinates, key: `${focusIncident.id}:${selectedTeamId ?? ''}` } : null;

  const selectTeam = (id) => {
    setSearchParams((prev) => {
      const next = new URLSearchParams(prev);
      next.delete('responder');
      if (id) {
        next.set('team', id);
        // A direct team selection supersedes any incident deep link.
        next.delete('incident');
      } else next.delete('team');
      return next;
    });
  };

  const statuses = ['all', 'en_route', 'dispatched', 'on_scene', 'available', 'unavailable'];
  const listed = teams.filter((t) => filter === 'all' || t.status === filter);

  const teamListPage = useMemo(() => slicePage(listed, listPage, TABLE_PAGE_SIZE), [listed, listPage]);
  const pagedListed = teamListPage.rows;

  return (
    <div className="grid gap-4 xl:h-[calc(100vh-7rem)] xl:grid-cols-[300px_1fr_320px]">
      <section className="panel flex min-h-0 flex-col" aria-labelledby="teams-title">
        <div className="border-b border-neutral-border p-4">
          <h1 id="teams-title" className="text-base font-bold text-neutral-text">Response Teams</h1>
          <p className="text-xs text-neutral-text-muted">Select a team to view assigned incident and live responder positions.</p>
          <div className="mt-3 flex flex-wrap items-center gap-1" role="group" aria-label="Filter teams by status">
            {statuses.map((s) => (
              <button key={s} type="button" aria-pressed={filter === s} onClick={() => setListParams({ filter: s, page: 1 })} className={`chip py-1 ${filter === s ? 'border-neutral-active bg-neutral-active text-neutral-on-dark' : 'border-neutral-border bg-neutral-surface text-neutral-text-muted hover:bg-neutral-bg'}`}>
                {s === 'all' ? 'All' : teamStatusMeta[s].label}
                <span className="font-mono opacity-70">{s === 'all' ? teams.length : teams.filter((t) => t.status === s).length}</span>
              </button>
            ))}
            <ResetFiltersButton onClick={() => setListParams(listFilterResetPatch(RESPONDER_LIST_QUERY))} />
          </div>
        </div>
        <ul className="min-h-0 flex-1 divide-y divide-neutral-border overflow-y-auto">
          {pagedListed.map((t) => (
            <li key={t.id}>
              {(() => {
                const teamLocations = authorizedLocations.filter((location) => location.teamId === t.id);
                const latestLocation = teamLocations[0];
                return (
              <button type="button" onClick={() => selectTeam(t.id)} aria-pressed={t.id === selectedTeamId} className={`w-full px-4 py-3 text-left focus:outline-none focus-visible:ring-2 focus-visible:ring-inset focus-visible:ring-neutral-border ${t.id === selectedTeamId ? 'bg-neutral-bg' : 'hover:bg-neutral-bg'}`}>
                <div className="flex items-center justify-between gap-2">
                  <p className="text-sm font-semibold text-neutral-text">{t.name}</p>
                  <StatusPill meta={teamStatusMeta[t.status]} />
                </div>
                <p className="mt-0.5 font-mono text-[11px] text-neutral-text-muted">{t.callsign} · {useMockData ? nearestStreet(t.position) : latestLocation ? `${latestLocation.coordinates[1].toFixed(5)}, ${latestLocation.coordinates[0].toFixed(5)}` : 'Live location unavailable'}</p>
                {!useMockData && <p className="mt-1 text-xs text-neutral-text-muted">{teamLocations.length} responder locations{latestLocation ? ` · updated ${timeAgo(latestLocation.receivedAt)}` : ''}</p>}
                {t.assignedIncidentId && (
                  <p className="mt-1 text-xs text-neutral-text-muted">
                    → {incidents.find((incident) => incident.id === t.assignedIncidentId)?.incidentCode ?? t.assignedIncidentId} {useMockData && (t.status === 'en_route' || t.status === 'dispatched') ? <span className="font-semibold">· ETA {t.etaMin} min</span> : null}
                  </p>
                )}
              </button>
                );
              })()}
            </li>
          ))}
        </ul>
        <TablePagination
          page={teamListPage.meta.page}
          totalPages={teamListPage.meta.totalPages}
          total={teamListPage.meta.total}
          limit={TABLE_PAGE_SIZE}
          rowLabel="teams"
          onPrevious={() => setListParams({ page: Math.max(1, listPage - 1) })}
          onNext={() => setListParams({ page: listPage + 1 })}
        />
      </section>

      <section className="relative min-h-[520px]" aria-label="Live responder map">
        <IncidentMap
          routeCoordinates={remainingLine}
          className="h-full min-h-[520px]"
          mode="pins"
          points={active.filter((incident) => Array.isArray(incident.coordinates)).map((incident) => ({ id: incident.id, label: incident.incidentCode, coordinates: incident.coordinates, severity: incident.severity, active: true }))}
          selectedTeamId={selectedTeamId}
          selectedIncidentId={assigned?.id ?? incidentParam}
          onSelectTeam={selectTeam}
          onSelectIncident={(id) => navigate(`/incidents?id=${id}`)}
          focus={focus}
          cluster={false}
          responders={selectedLocations}
          responderClock={trackingClock}
          fitResponderFocus={Boolean(selectedTeamId || incidentParam)}
        />
        {selected && (
          <div className="absolute inset-x-3 bottom-14 z-10 mx-auto max-w-xl rounded-lg border border-neutral-border bg-neutral-surface p-4 shadow-lg sm:bottom-12">
            <div className="flex items-start justify-between gap-3">
              <div>
                <div className="flex items-center gap-2">
                  <p className="text-base font-bold text-neutral-text">{selected.name}</p>
                  <StatusPill meta={teamStatusMeta[selected.status]} />
                </div>
                <p className="text-xs text-neutral-text-muted">{selected.department} · Leader: {selected.leader} · {selected.members.length} members</p>
              </div>
              <button type="button" onClick={() => selectTeam(null)} className="rounded-md p-1 text-neutral-text-muted hover:bg-neutral-bg" aria-label="Close team panel">
                <XIcon className="h-4 w-4" />
              </button>
            </div>
            <dl className="mt-3 grid grid-cols-2 gap-3 text-sm sm:grid-cols-4">
              <div><dt className="eyebrow">Live responders</dt><dd className="text-neutral-text">{selectedResponderLocations.length || 'No live locations'}</dd></div>
              <div><dt className="eyebrow">Assigned</dt><dd className="font-mono text-xs text-neutral-text">{assigned ? assigned.id : '—'}</dd>{assigned && <dd><StatusPill meta={severityMeta[assigned.severity]} className="mt-0.5" /></dd>}</div>
              <div><dt className="eyebrow">Tracking</dt><dd className="text-neutral-text">{selectedResponderLocations.length ? (isResponderLocationStale(selectedResponderLocations[0], trackingClock) ? 'Stale' : 'Live') : 'Location unavailable'}</dd></div>
              <div><dt className="eyebrow">Last updated</dt><dd className="text-neutral-text">{selectedResponderLocations.length ? timeAgo(selectedResponderLocations[0].receivedAt) : '—'}</dd></div>
            </dl>
            <p className="mt-3 text-sm text-neutral-text" role="status">
              {selectedRoute
                ? `${trackingError || !trackingConnected || trackingClock - Date.parse(selectedRoute.progress?.capturedAt ?? selectedRoute.updatedAt) > 30_000 ? 'Last known route' : 'Estimated remaining'}: ${Math.ceil((selectedRoute.progress?.remainingDurationSeconds ?? selectedRoute.durationSeconds) / 60)} min · ${((selectedRoute.progress?.remainingDistanceMeters ?? selectedRoute.distanceMeters) / 1000).toFixed(1)} km`
                : trackingError || 'Route and ETA unavailable until an assigned responder opens navigation.'}
            </p>
            {selected.status === 'on_scene' && (
              <div className="mt-3 flex items-center gap-3 rounded-md border border-dashed border-primary-tint-1 bg-primary-tint-2 p-3 text-sm text-primary-shade-2">
                <CameraIcon className="h-4 w-4 shrink-0" aria-hidden="true" />
                <p><span className="font-semibold">On Scene.</span> Team arrived at {assigned?.location ?? 'the incident'}. On-scene reports and photos from the team will appear here.</p>
              </div>
            )}
            <div className="mt-3 flex flex-wrap gap-2">
              <Button size="small" leftIcon={<ExternalLinkIcon className="h-3.5 w-3.5" />} disabled={!assigned} onClick={() => assigned && navigate(`/incidents?id=${assigned.id}`)}>Open related incident</Button>
              <Button size="small" variant="secondary" leftIcon={<InfoIcon className="h-3.5 w-3.5" />} onClick={() => setDetailsOpen(true)}>View team details</Button>
            </div>
          </div>
        )}
      </section>

      <section className="panel flex min-h-0 flex-col" aria-labelledby="feed-title">
        <div className="flex items-center justify-between border-b border-neutral-border p-4">
          <h2 id="feed-title" className="text-base font-bold text-neutral-text">Live Feed</h2>
          <span className="inline-flex items-center gap-1.5 font-mono text-[11px] text-neutral-text-muted"><span className={`h-1.5 w-1.5 rounded-full ${trackingError ? 'bg-alert-critical-text' : 'bg-neutral-active'}`} aria-hidden="true" />{trackingError ? 'Unavailable' : trackingConnected ? 'Connected' : 'Reconnecting · backup refresh'}</span>
        </div>
        <div className="border-b border-neutral-border px-4 py-3">
          <p className="eyebrow mb-2">GPS updates</p>
          <ul className="space-y-1.5" aria-live="polite">
            {useMockData ? gpsFeed.map((t) => (
              <li key={t.id} className="flex items-center gap-2 font-mono text-[11px] text-neutral-text-muted"><SatelliteIcon className="h-3 w-3 text-neutral-text-muted" aria-hidden="true" /><span className="w-12 text-neutral-text-muted">{formatTime(t.lastGps)}</span><span className="font-semibold">{t.callsign}</span><span className="truncate text-neutral-text-muted">Mock location</span></li>
            )) : selectedLocations.slice(0, 8).map((location) => (
              <li key={responderMarkerKey(location)}>
                <button type="button" aria-pressed={selectedResponderId === location.responderId}
                  className="flex w-full cursor-pointer items-center gap-2 text-left text-xs text-neutral-text-muted"
                  onClick={() => setSearchParams((previous) => {
                    const next = new URLSearchParams(previous);
                    if (selectedResponderId === location.responderId) next.delete('responder');
                    else next.set('responder', location.responderId);
                    return next;
                  })}>
                  <SatelliteIcon className="h-3 w-3 shrink-0" aria-hidden="true" />
                  <span className="font-semibold">{location.responderName}</span>
                  <span className="truncate">{location.teamName} · {timeAgo(location.freshnessAt ?? location.capturedAt ?? location.receivedAt)}
                    {Number.isFinite(location.accuracyMeters) ? ` · ±${Math.round(location.accuracyMeters)} m` : ''}
                    {!trackingConnected || isResponderLocationStale(location, trackingClock) ? ' · Last known' : location.accuracyMeters > 35 ? ' · Approximate' : ' · Live'}
                  </span>
                </button>
              </li>
            ))}
            {!useMockData && trackingError && <li role="status" className="text-xs text-alert-critical-text">{trackingError}</li>}
            {!useMockData && !trackingError && selectedLocations.length === 0 && <li className="text-xs text-neutral-text-muted">No active responder has shared a recent GPS location.</li>}
          </ul>
        </div>
        <ul className="min-h-0 flex-1 divide-y divide-neutral-border overflow-y-auto" aria-live="polite">
          {feed.map((n) => (
            <li key={n.id}>
              <NotificationItem notification={n} compact onOpen={() => { markRead(n.id); if (n.incidentId) navigate(`/incidents?id=${n.incidentId}`); }} onMarkRead={() => markRead(n.id)} />
            </li>
          ))}
        </ul>
      </section>

      <TeamDetailsDrawer team={detailsOpen ? selected : null} onClose={() => setDetailsOpen(false)} />
    </div>
  );
}
