import { useEffect, useRef, useState } from 'react';
import 'mapbox-gl/dist/mapbox-gl.css';
import { MANILA_INITIAL_BOUNDS, toHeatCollection } from '../../utils/incidentMapData.js';
import { severityMeta } from '../../utils/status.js';
import { mountCenterMarker, mountIncidentMarker, mountResponderMarker } from './IncidentMarker.jsx';
import { parseMapBounds } from '../../utils/mapBounds.js';
import { responderFocusBounds, responderPointsByIdentity, syncResponderMarkers } from './responderMapData.js';

const accessToken = import.meta.env.VITE_MAPBOX_ACCESS_TOKEN?.trim();
const EMPTY = [];
const HEAT_ID = 'firewatch-active-incident-density';
const ROUTE_ID = 'firewatch-assigned-response-route';
const cameraBounds = parseMapBounds(import.meta.env.VITE_MAP_BOUNDS_ENABLED, import.meta.env.VITE_MAP_BOUNDS_GEOJSON)?.cameraBounds;

export function IncidentMap({
  className = '',
  ariaLabel = 'Map of the City of Manila, Philippines',
  mode = 'base',
  points = EMPTY,
  responders = EMPTY,
  responderClock = 0,
  fitResponderFocus = false,
  routeCoordinates = EMPTY,
  focus,
  onSelectIncident,
  onSelectPoint,
  dataMessage,
}) {
  const container = useRef(null);
  const map = useRef(null);
  const sdk = useRef(null);
  const markers = useRef(new Map());
  const fittedResponderFocus = useRef(null);
  const [state, setState] = useState('loading');
  const [focusLng, focusLat] = focus?.coordinates ?? [];
  const focusKey = focus?.key;

  useEffect(() => {
    if (!accessToken?.startsWith('pk.') || !container.current) return undefined;
    let disposed = false;
    let observer;
    let instance;
    let loaded = false;
    const markerStore = markers.current;

    import('mapbox-gl/esm').then((mapbox) => {
      if (disposed) return;
      if (!mapbox.supported()) {
        setState('unsupported');
        return;
      }
      sdk.current = mapbox;
      instance = new mapbox.Map({
        container: container.current,
        accessToken,
        style: 'mapbox://styles/mapbox/streets-v12',
        bounds: cameraBounds ?? MANILA_INITIAL_BOUNDS,
        ...(cameraBounds && { maxBounds: cameraBounds }),
        fitBoundsOptions: { padding: 24, duration: 0 },
        scrollZoom: false,
      });
      map.current = instance;
      instance.addControl(new mapbox.NavigationControl({ showCompass: false }), 'top-right');
      instance.on('load', () => {
        if (disposed) return;
        loaded = true;
        setState('ready');
      });
      instance.on('error', () => {
        if (!disposed && !loaded) setState('unavailable');
      });
      if (typeof ResizeObserver === 'function') {
        observer = new ResizeObserver(() => instance.resize());
        observer.observe(container.current);
      }
    }).catch(() => {
      if (!disposed) setState('unavailable');
    });

    return () => {
      disposed = true;
      observer?.disconnect();
      for (const entry of markerStore.values()) {
        entry.marker.remove();
        if (entry.frame != null) cancelAnimationFrame(entry.frame);
        entry.unmount();
      }
      markerStore.clear();
      instance?.remove();
      map.current = null;
      sdk.current = null;
    };
  }, []);

  useEffect(() => {
    if (state !== 'ready' || !map.current) return;
    const instance = map.current;
    const store = markers.current;

    if (mode === 'heat') {
      const data = toHeatCollection(points);
      const source = instance.getSource(HEAT_ID);
      if (source) {
        source.setData(data);
      } else {
        instance.addSource(HEAT_ID, { type: 'geojson', data });
        instance.addLayer({
          id: HEAT_ID,
          type: 'heatmap',
          source: HEAT_ID,
          paint: {
            'heatmap-weight': 1,
            'heatmap-radius': ['interpolate', ['linear'], ['zoom'], 9, 14, 16, 36],
            'heatmap-intensity': ['interpolate', ['linear'], ['zoom'], 9, 0.8, 16, 1.6],
            'heatmap-color': [
              'interpolate', ['linear'], ['heatmap-density'],
              0, 'rgba(234,88,12,0)', 0.25, '#fed7aa',
              0.5, '#fb923c', 0.75, '#dc2626', 1, '#991b1b',
            ],
          },
        });
      }
    } else if (instance.getSource(HEAT_ID)) {
      instance.removeLayer(HEAT_ID);
      instance.removeSource(HEAT_ID);
    }

    const pinPoints = mode === 'pins' ? points : EMPTY;
    const pinIds = new Set(pinPoints.map(({ id }) => `pin:${id}`));
    for (const [id, entry] of store) {
      if (id.startsWith('pin:') && !pinIds.has(id)) {
        entry.marker.remove();
        entry.unmount();
        store.delete(id);
      }
    }
    for (const point of pinPoints) {
      const color = severityMeta[point.severity]?.hex ?? '#dc2626';
      const select = onSelectPoint ?? onSelectIncident;
      const markerId = `pin:${point.id}`;
      let entry = store.get(markerId);
      if (!entry) {
        const { element, unmount } = point.kind === 'center' ? mountCenterMarker() : mountIncidentMarker();
        entry = { marker: new sdk.current.Marker({ element, anchor: 'bottom' }), unmount };
        entry.marker.setLngLat(point.coordinates).addTo(instance);
        store.set(markerId, entry);
      }
      entry.marker.setLngLat(point.coordinates);
      const element = entry.marker.getElement();
      element.style.color = point.kind === 'center' ? '#047857' : color;
      element.dataset.active = String(point.active === true);
      element.setAttribute('aria-label', point.label);
      element.title = point.label;
      element.setAttribute('role', select ? 'button' : 'img');
      element.tabIndex = select ? 0 : -1;
      element.style.cursor = select ? 'pointer' : '';
      element.onclick = select ? () => select(point.id) : null;
      element.onkeydown = select ? (event) => {
        if (event.key === 'Enter' || event.key === ' ') {
          event.preventDefault();
          event.stopPropagation();
          select(point.id);
        }
      } : null;
    }
    syncResponderMarkers(store, instance, sdk.current.Marker, mountResponderMarker, responders, responderClock);
  }, [state, mode, points, responders, responderClock, onSelectIncident, onSelectPoint]);

  useEffect(() => {
    if (state !== 'ready' || !map.current) return;
    const instance = map.current;
    const valid = Array.isArray(routeCoordinates) && routeCoordinates.length >= 2 && routeCoordinates.every((point) =>
      Array.isArray(point) && point.length === 2 && Number.isFinite(point[0]) && Number.isFinite(point[1])
    );
    const data = { type: 'FeatureCollection', features: valid ? [{ type: 'Feature', geometry: { type: 'LineString', coordinates: routeCoordinates }, properties: {} }] : [] };
    const source = instance.getSource(ROUTE_ID);
    if (source) source.setData(data);
    else {
      instance.addSource(ROUTE_ID, { type: 'geojson', data });
      instance.addLayer({ id: ROUTE_ID, type: 'line', source: ROUTE_ID, paint: { 'line-color': '#0369a1', 'line-width': 5, 'line-opacity': 0.9 } });
    }
  }, [state, routeCoordinates]);

  useEffect(() => {
    if (state === 'ready' && Number.isFinite(focusLng) && Number.isFinite(focusLat)) {
      map.current?.jumpTo({ center: [focusLng, focusLat], zoom: 15 });
    }
  }, [state, focusLng, focusLat, focusKey]);

  // Fit the selected incident and its responder pins once per selection, when
  // the first real fix arrives. Do not reset camera on ordinary GPS polls.
  useEffect(() => {
    if (!fitResponderFocus || state !== 'ready' || !Number.isFinite(focusLng) || !Number.isFinite(focusLat)) {
      fittedResponderFocus.current = null;
      return;
    }
    const key = JSON.stringify([focusKey, focusLng, focusLat]);
    if (key === fittedResponderFocus.current || !responderPointsByIdentity(responders).size) return;
    const bounds = responderFocusBounds([focusLng, focusLat], responders);
    if (bounds[0][0] !== bounds[1][0] || bounds[0][1] !== bounds[1][1]) {
      map.current?.fitBounds(bounds, { padding: { top: 60, bottom: 180, left: 45, right: 45 }, maxZoom: 15, duration: 0 });
    }
    fittedResponderFocus.current = key;
  }, [state, focusLng, focusLat, focusKey, responders, fitResponderFocus]);

  const configured = accessToken?.startsWith('pk.');
  const message = !configured
    ? 'Map unavailable. A public Mapbox token must be configured.'
    : {
        loading: 'Loading map…',
        unsupported: 'Map unavailable on this browser.',
        unavailable: 'Map unavailable. Check your connection and try again.',
      }[state];

  return (
    <div
      className={`relative min-h-48 overflow-hidden rounded-lg border border-neutral-border bg-neutral-bg ${className}`}
      role="region"
      aria-label={ariaLabel}
    >
      {/* Mapbox sets its container to relative; preserve full-panel positioning. */}
      <div ref={container} className="inset-0" style={{ position: 'absolute' }} />
      {message && (
        <div className="absolute inset-0 z-[3] flex items-center justify-center bg-neutral-bg p-4 text-center" role="status">
          {configured && state === 'loading'
            ? <ReadSkeleton rows={3} className="w-full max-w-sm" />
            : <p className="text-sm text-neutral-text-muted">{message}</p>}
        </div>
      )}
      {state === 'ready' && dataMessage && (
        <p role="status" className="pointer-events-none absolute left-2 top-2 z-[2] max-w-[70%] rounded bg-neutral-surface/95 px-2 py-1 text-xs text-neutral-text">
          {dataMessage}
        </p>
      )}
      {state === 'ready' && mode === 'heat' && points.length > 0 && (
        <div className="pointer-events-none absolute bottom-7 left-2 z-[2] rounded bg-neutral-surface/95 px-2 py-1 text-xs text-neutral-text">
          <span className="block">Active incident density</span>
          <div aria-hidden="true" className="my-1 h-1.5 bg-linear-to-r from-orange-200 via-orange-400 to-red-800" />
          <span className="block">Low to high</span>
        </div>
      )}
    </div>
  );
}
import { ReadSkeleton } from '../ReadSkeleton.jsx';
