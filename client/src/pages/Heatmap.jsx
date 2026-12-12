import { useEffect, useRef, useState } from 'react';
import { MapPinIcon } from 'lucide-react';
import { PageHeader } from '../components/PageHeader.jsx';
import { IncidentMap } from '../components/map/IncidentMap.jsx';
import { Checkbox } from '../components/Checkbox.jsx';
import { Select } from '../components/Select.jsx';
import { useActiveMapIncidents } from '../hooks/useActiveMapIncidents.js';
import { toIncidentMapPoint } from '../utils/incidentMapData.js';
import { countBy, filterByRange, rangeBounds, rangeLabels } from '../utils/analytics.js';
import { severityMeta } from '../utils/status.js';
import { TablePagination } from '../components/TablePagination.jsx';
import { TABLE_PAGE_SIZE } from '../constants/pagination.js';
import { slicePage } from '../utils/clientPagination.js';
import { useListQueryParams, parsePageParam } from '../hooks/useListQueryParams.js';
import { ResetFiltersButton } from '../components/ResetFiltersButton.jsx';

const allSeverities = ['critical', 'high', 'moderate', 'low'];

export function Heatmap() {
  const { incidents, useMockData, loaded, error } = useActiveMapIncidents();
  const [range, setRange] = useState('all');
  const [severities, setSeverities] = useState(allSeverities);
  const [focus, setFocus] = useState(null);
  const [params, setParams] = useListQueryParams({
    page: { key: 'hotspotPage', default: 1, parse: parsePageParam },
  });
  const mapColRef = useRef(null);
  const filtersRef = useRef(null);
  const [panelMaxHeight, setPanelMaxHeight] = useState(null);

  const candidates = incidents.flatMap((incident) => {
    if (!severities.includes(incident.severity)) return [];
    const point = toIncidentMapPoint(incident, useMockData);
    if (!point) return [];
    return [{ ...point, date: incident.reportedAt, location: incident.location || 'Location not named' }];
  });
  const points = range === 'all' ? candidates : filterByRange(candidates, rangeBounds(range));
  const locations = countBy(points, (point) => point.location);
  const page = slicePage(locations, params.page, TABLE_PAGE_SIZE);
  const maxCount = locations[0]?.value ?? 1;

  const toggleSeverity = (severity) => {
    setSeverities((current) => current.includes(severity)
      ? current.filter((value) => value !== severity)
      : [...current, severity]);
    setParams({ page: 1 });
  };

  useEffect(() => {
    const mapElement = mapColRef.current;
    const filtersElement = filtersRef.current;
    if (!mapElement || !filtersElement) return undefined;
    const wide = window.matchMedia('(min-width: 1280px)');
    const resize = () => setPanelMaxHeight(wide.matches
      ? Math.max(160, mapElement.offsetHeight - filtersElement.offsetHeight - 16)
      : null);
    resize();
    const observer = new ResizeObserver(resize);
    observer.observe(mapElement);
    observer.observe(filtersElement);
    wide.addEventListener('change', resize);
    return () => {
      observer.disconnect();
      wide.removeEventListener('change', resize);
    };
  }, []);

  return (
    <div>
      <PageHeader title="Fire Incident Heatmap" description="Location density for active, unresolved fire incidents." />
      <div className="grid grid-cols-1 gap-5 xl:grid-cols-[1fr_320px] xl:items-start">
        <div ref={mapColRef} className="min-h-0">
          <IncidentMap
            className="h-[520px] xl:h-[calc(100vh-12rem)]"
            mode="heat"
            points={points}
            focus={focus}
            ariaLabel="Heatmap of active FireWatch incidents"
            dataMessage={error ?? (!loaded ? 'Loading active incidents…' : (points.length === 0 ? 'No active incident locations match these filters.' : null))}
          />
        </div>
        <aside className="space-y-4 xl:min-h-0">
          <section ref={filtersRef} className="panel shrink-0 space-y-4 p-4" aria-label="Heatmap filters">
            <Select
              label="Date range"
              value={range}
              onChange={(value) => { setRange(value); setParams({ page: 1 }); }}
              options={[{ value: 'all', label: 'All active incidents' }, ...['week', 'month', 'quarter'].map((key) => ({ value: key, label: rangeLabels[key] }))]}
            />
            <fieldset>
              <legend className="mb-2 text-sm font-medium text-neutral-text">Fire severity</legend>
              <div className="grid grid-cols-2 gap-2">
                {allSeverities.map((severity) => {
                  const Icon = severityMeta[severity].icon;
                  return (
                    <Checkbox
                      key={severity}
                      size="sm"
                      checked={severities.includes(severity)}
                      onChange={() => toggleSeverity(severity)}
                      label={<span className="inline-flex items-center gap-1 text-sm"><Icon className="h-3.5 w-3.5" style={{ color: severityMeta[severity].hex }} aria-hidden="true" />{severityMeta[severity].label}</span>}
                    />
                  );
                })}
              </div>
            </fieldset>
            <ResetFiltersButton onClick={() => {
              setRange('all');
              setSeverities(allSeverities);
              setParams({ page: 1 });
            }} />
          </section>

          <section
            className="panel flex min-h-0 flex-col gap-3 p-4"
            style={panelMaxHeight != null ? { height: panelMaxHeight, maxHeight: panelMaxHeight } : undefined}
            aria-labelledby="hotspots-title"
          >
            <div className="flex shrink-0 items-baseline justify-between gap-2">
              <h2 id="hotspots-title" className="text-sm font-bold text-neutral-text">Active incident locations</h2>
              <span className="font-mono text-[11px] text-neutral-text-muted">{points.length} mapped</span>
            </div>
            {page.rows.length ? (
              <ol className="min-h-0 flex-1 space-y-2.5 overflow-y-auto overscroll-contain">
                {page.rows.map((location) => (
                  <li key={location.name}>
                    <button type="button" onClick={() => {
                      const point = points.find((entry) => entry.location === location.name);
                      if (point) setFocus({ coordinates: point.coordinates, key: Date.now() });
                    }} className="w-full text-left focus:outline-none focus-visible:ring-2 focus-visible:ring-neutral-border">
                      <div className="flex items-center justify-between gap-2 text-sm">
                        <span className="flex items-center gap-2 font-medium text-neutral-text"><MapPinIcon className="h-3.5 w-3.5 shrink-0 text-neutral-text-muted" aria-hidden="true" />{location.name}</span>
                        <span className="font-mono text-xs text-neutral-text-muted">{location.value}</span>
                      </div>
                      <div className="mt-1 h-1.5 overflow-hidden rounded-full bg-neutral-bg">
                        <div className="h-full rounded-full bg-alert-high-text" style={{ width: `${(location.value / maxCount) * 100}%` }} />
                      </div>
                    </button>
                  </li>
                ))}
              </ol>
            ) : (
              <p className="min-h-0 flex-1 text-sm text-neutral-text-muted">{error ?? (!loaded ? 'Loading active incidents…' : 'No active incident locations match these filters.')}</p>
            )}
            <TablePagination
              className="shrink-0 rounded-md border border-neutral-border"
              page={page.meta.page}
              totalPages={page.meta.totalPages}
              total={page.meta.total}
              limit={TABLE_PAGE_SIZE}
              rowLabel="locations"
              onPrevious={() => setParams({ page: Math.max(1, params.page - 1) })}
              onNext={() => setParams({ page: params.page + 1 })}
            />
          </section>
        </aside>
      </div>
    </div>
  );
}
