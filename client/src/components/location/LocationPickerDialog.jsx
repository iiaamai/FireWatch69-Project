import { useEffect, useRef, useState } from 'react';
import { createPortal } from 'react-dom';
import { MapPin } from 'lucide-react';
import 'mapbox-gl/dist/mapbox-gl.css';
import { Button } from '../Button.jsx';
import { SuggestionField } from '../SuggestionField.jsx';
import { ReadSkeleton } from '../ReadSkeleton.jsx';
import { geocodeLocation, mapboxToken, validCoordinates } from '../../utils/locationGeocoding.js';
import { MANILA_INITIAL_BOUNDS } from '../../utils/incidentMapData.js';

export function LocationPickerDialog({ initial, onCancel, onConfirm }) {
  const dialog = useRef(null);
  const container = useRef(null);
  const map = useRef(null);
  const initialValue = useRef(initial);
  const pending = useRef(null);
  const searchSelection = useRef(null);
  const gpsRequest = useRef(0);
  const [attempt, setAttempt] = useState(0);
  const [status, setStatus] = useState(mapboxToken.startsWith('pk.') ? 'loading' : 'unavailable');
  const [point, setPoint] = useState(validCoordinates(initial?.coordinates) ? initial.coordinates : null);
  const [address, setAddress] = useState(initial?.address ?? '');
  const [moving, setMoving] = useState(false);
  const [lookup, setLookup] = useState(Boolean(initial?.coordinates));
  const [message, setMessage] = useState('');
  const [query, setQuery] = useState(validCoordinates(initial?.coordinates) ? '' : initial?.address ?? '');
  const [results, setResults] = useState([]);
  const [searchError, setSearchError] = useState('');
  const [searchLoading, setSearchLoading] = useState(Boolean(initial?.address && !validCoordinates(initial?.coordinates)));
  const [gpsLoading, setGpsLoading] = useState(false);
  const [approximate, setApproximate] = useState(false);

  useEffect(() => {
    const element = dialog.current;
    element.showModal();
    return () => element.close();
  }, []);

  useEffect(() => {
    if (!mapboxToken.startsWith('pk.')) return undefined;
    let disposed = false;
    let instance;
    let resizeObserver;
    const timeout = window.setTimeout(() => { if (!disposed) setStatus('unavailable'); }, 20000);
    import('mapbox-gl').then(({ default: sdk }) => {
      if (disposed) return;
      if (!sdk.supported()) { setStatus('unavailable'); return; }
      const saved = initialValue.current?.coordinates;
      instance = new sdk.Map({
        container: container.current, accessToken: mapboxToken,
        style: 'mapbox://styles/mapbox/streets-v12',
        ...(validCoordinates(saved) ? { center: saved, zoom: 15 } : { bounds: MANILA_INITIAL_BOUNDS }),
        scrollZoom: true,
      });
      map.current = instance;
      // Mapbox adds its own positioning class to the container. Resize after
      // the dialog enters the top layer and whenever its dimensions change.
      resizeObserver = new ResizeObserver(() => instance?.resize());
      resizeObserver.observe(container.current);
      requestAnimationFrame(() => { if (!disposed) instance?.resize(); });
      instance.addControl(new sdk.NavigationControl({ showCompass: false }), 'top-right');
      const selectCenter = () => {
        const center = instance.getCenter();
        const coordinates = [center.lng, center.lat];
        if (validCoordinates(coordinates)) {
          if (pending.current !== 'gps') setApproximate(false);
          setPoint(coordinates);
          const selected = pending.current === 'search' ? searchSelection.current : null;
          setAddress(selected && Math.abs(selected.coordinates[0] - coordinates[0]) < 1e-6 &&
            Math.abs(selected.coordinates[1] - coordinates[1]) < 1e-6 ? selected.address : '');
          setLookup(true);
          setMoving(false);
        }
      };
      instance.on('load', () => { window.clearTimeout(timeout); if (!disposed) setStatus('ready'); });
      instance.on('dragstart', () => { pending.current = 'drag'; setMoving(true); });
      instance.on('dragend', () => { pending.current = 'drag'; });
      instance.on('movestart', (event) => {
        if (event.originalEvent?.type === 'keydown') {
          pending.current = 'keyboard';
          setMoving(true);
        }
      });
      instance.on('zoomstart', (event) => {
        if (event.originalEvent && initialValue.current?.coordinates) {
          pending.current = 'zoom';
          setMoving(true);
        }
      });
      instance.on('zoomstart', () => { if (pending.current) setMoving(true); });
      instance.on('moveend', () => {
        if (disposed || !pending.current) return;
        selectCenter();
        pending.current = null;
      });
      instance.on('error', () => { if (!disposed && !instance.loaded()) setStatus('unavailable'); });
    }).catch(() => { if (!disposed) setStatus('unavailable'); });
    return () => {
      disposed = true;
      window.clearTimeout(timeout);
      resizeObserver?.disconnect();
      instance?.remove();
      map.current = null;
    };
  }, [attempt]);

  useEffect(() => {
    if (!point) return undefined;
    const controller = new AbortController();
    const timer = window.setTimeout(async () => {
      setLookup(true);
      try {
        const rows = await geocodeLocation(point.join(','), controller.signal, true);
        if (!controller.signal.aborted) {
          setAddress(rows[0]?.address ?? '');
          setMessage(rows.length ? '' : 'No address found for this point.');
        }
      } catch {
        if (!controller.signal.aborted) setMessage('Address lookup unavailable.');
      } finally {
        if (!controller.signal.aborted) setLookup(false);
      }
    }, 400);
    return () => { controller.abort(); window.clearTimeout(timer); };
  }, [point]);

  useEffect(() => {
    if (query.trim().length < 2) return undefined;
    const controller = new AbortController();
    const timer = window.setTimeout(async () => {
      try {
        const center = map.current?.getCenter();
        const rows = await geocodeLocation(query.trim(), controller.signal, false,
          center ? [center.lng, center.lat] : [120.9842, 14.5995]);
        if (!controller.signal.aborted) { setResults(rows); setSearchError(rows.length ? '' : 'No matches found.'); }
      } catch {
        if (!controller.signal.aborted) setSearchError('Search unavailable. Try again.');
      } finally {
        if (!controller.signal.aborted) setSearchLoading(false);
      }
    }, 350);
    return () => { controller.abort(); window.clearTimeout(timer); };
  }, [query]);

  function choose(result) {
    if (!map.current || status !== 'ready') return;
    gpsRequest.current += 1;
    setGpsLoading(false);
    setApproximate(false);
    setQuery('');
    setResults([]);
    setSearchError('');
    pending.current = 'search';
    searchSelection.current = result;
    setMoving(true);
    const center = map.current.getCenter();
    if (Math.abs(center.lng - result.coordinates[0]) < 1e-8 && Math.abs(center.lat - result.coordinates[1]) < 1e-8) {
      pending.current = null;
      setPoint([...result.coordinates]);
      setAddress(result.address);
      setLookup(true);
      setMoving(false);
    } else {
      map.current.flyTo({ center: result.coordinates, zoom: 15 });
    }
    // Search text remains separate from the confirmed map point.
  }

  function cancelGps() {
    gpsRequest.current += 1;
    setGpsLoading(false);
  }

  function useCurrentLocation() {
    if (!navigator.geolocation || status !== 'ready' || gpsLoading) {
      if (!navigator.geolocation) setMessage('Current location is unavailable in this browser. Search or move the map to choose a location.');
      return;
    }
    const request = ++gpsRequest.current;
    setGpsLoading(true);
    setMessage('');
    try {
      navigator.geolocation.getCurrentPosition((position) => {
        if (request !== gpsRequest.current) return;
        const coordinates = [position.coords.longitude, position.coords.latitude];
        if (!validCoordinates(coordinates)) {
          setGpsLoading(false);
          setMessage('Current location is invalid. Search or move the map to choose a location.');
          return;
        }
        const isApproximate = position.coords.accuracy > 50;
        setPoint(coordinates);
        setAddress('');
        setLookup(true);
        setApproximate(isApproximate);
        setMoving(true);
        pending.current = 'gps';
        try {
          const center = map.current?.getCenter();
          if (center && Math.abs(center.lng - coordinates[0]) < 1e-8 && Math.abs(center.lat - coordinates[1]) < 1e-8) {
            pending.current = null;
            setMoving(false);
          } else {
            map.current?.flyTo({ center: coordinates, zoom: 15 });
          }
          setGpsLoading(false);
        } catch {
          pending.current = null;
          setMoving(false);
          setGpsLoading(false);
          setMessage('Could not move the map to your location. Please try again or move the map manually.');
        }
      }, (error) => {
        if (request !== gpsRequest.current) return;
        setGpsLoading(false);
        setMessage(error.code === error.PERMISSION_DENIED
          ? 'Location permission was denied. Allow location access or search/move the map to choose a location.'
          : 'Could not get your current location. Check GPS and try again, or search/move the map.');
      }, { enableHighAccuracy: true, timeout: 15000, maximumAge: 0 });
    } catch {
      if (request === gpsRequest.current) {
        setGpsLoading(false);
        setMessage('Could not get your current location. Check GPS and try again, or search/move the map.');
      }
    }
  }

  function retry() {
    if (!mapboxToken.startsWith('pk.')) return;
    setStatus('loading');
    pending.current = null;
    setMoving(false);
    initialValue.current = { coordinates: point, address };
    setAttempt((n) => n + 1);
  }

  return createPortal(
    <dialog ref={dialog} aria-label="Pick location" onCancel={(event) => { event.preventDefault(); if (!gpsLoading) onCancel(); }}
      onKeyDown={(event) => { if (event.key === 'Escape') event.stopPropagation(); }}
      className="fixed inset-0 m-auto max-h-[90vh] w-[min(94vw,42rem)] overflow-y-auto rounded-lg border border-neutral-border bg-neutral-surface p-4 text-neutral-text shadow-lg backdrop:bg-black/40">
      <div inert={gpsLoading}>
      <h2 className="mb-3 text-lg font-bold">Pick location</h2>
      <div className="relative">
      <SuggestionField label="Search address" placeholder="Search address or landmark" value={query}
        onChange={(value) => { setQuery(value); setResults([]); setSearchError(''); setSearchLoading(value.trim().length >= 2); }}
        loading={searchLoading} error={searchError}
        options={results.map((result) => ({ value: result.coordinates.join(','), label: result.address, result }))}
        onSelect={(option) => choose(option.result)} />
      </div>
      <div className="relative my-3 h-64 overflow-hidden rounded-md bg-neutral-bg sm:h-80">
        <div className="absolute inset-0"><div ref={container} className="h-full w-full" /></div>
        {status === 'ready' && <div className="pointer-events-none absolute left-1/2 top-1/2 z-10 -translate-x-1/2 -translate-y-full text-red-700">
          <MapPin className="h-9 w-9 fill-red-700 stroke-white drop-shadow-md" />
        </div>}
        {status !== 'ready' && <div className="absolute inset-0 flex flex-col items-center justify-center gap-2 bg-neutral-bg">
          {status === 'loading' ? <ReadSkeleton rows={3} className="w-full max-w-sm" /> : <p>Map unavailable.</p>}
          {status === 'unavailable' && <Button variant="secondary" onClick={retry}>Retry map</Button>}
        </div>}
      </div>
      <p role="status" className="text-sm text-neutral-text-muted">
        {moving ? 'Moving map…' : lookup ? 'Looking up address…' : address || (point ? point.join(', ') : 'Pan the map or select a search result.')}
      </p>
      {approximate && <p className="mt-1 text-xs text-neutral-text-muted">Approximate location. Check or adjust the pin before confirming.</p>}
      {message && <p className="text-xs text-neutral-text-muted">{message}</p>}
      <div className="mt-3 flex justify-end">
        <Button variant="secondary" onClick={useCurrentLocation} disabled={status !== 'ready' || gpsLoading}>
          Use current location
        </Button>
      </div>
      <div className="mt-4 flex flex-wrap justify-end gap-2">
        <Button variant="secondary" onClick={onCancel}>Cancel</Button>
        <Button disabled={!point || moving || lookup || status !== 'ready'} onClick={() => onConfirm({ coordinates: point, address })}>Confirm location</Button>
      </div>
      </div>
      {gpsLoading && (
        <div className="fixed inset-0 z-[70] flex items-center justify-center bg-black/40 p-4" role="alertdialog" aria-modal="true" aria-labelledby="location-gps-title">
          <div className="w-full max-w-sm rounded-lg border border-neutral-border bg-neutral-surface p-5 text-neutral-text shadow-xl">
            <div className="flex items-center gap-3">
              <span className="h-5 w-5 shrink-0 animate-spin rounded-full border-2 border-neutral-text-muted border-t-transparent" aria-hidden="true" />
              <h2 id="location-gps-title" className="text-base font-semibold">Finding your current location</h2>
            </div>
            <p className="mt-3 text-sm text-neutral-text-muted">Please wait while we check your device location.</p>
            <div className="mt-4 flex justify-end">
              <Button variant="secondary" onClick={cancelGps} autoFocus>Cancel</Button>
            </div>
          </div>
        </div>
      )}
    </dialog>, document.body,
  );
}
