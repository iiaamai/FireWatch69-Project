import { useEffect, useMemo, useState } from 'react';
import { PlusIcon, MapPinIcon, FlameIcon, ImageOffIcon } from 'lucide-react';
import { PageHeader } from '../components/PageHeader.jsx';
import { Button } from '../components/Button.jsx';
import { StatusPill } from '../components/StatusPill.jsx';
import { IncidentMap } from '../components/map/IncidentMap.jsx';
import { CapacityBar } from '../components/evacuation/CapacityBar.jsx';
import { CenterDetailDrawer } from '../components/evacuation/CenterDetailDrawer.jsx';
import { CenterFormDialog } from '../components/evacuation/CenterFormDialog.jsx';
import { TablePagination } from '../components/TablePagination.jsx';
import { useAppData } from '../contexts/AppDataContext.jsx';
import { centerStatusMeta, isActiveIncident } from '../utils/status.js';
import { distance, formatMeters } from '../utils/geo.js';
import { timeAgo } from '../utils/time.js';
import { TABLE_PAGE_SIZE } from '../constants/pagination.js';
import { paginationMetaFromTotal, slicePage } from '../utils/clientPagination.js';
import { fetchEvacuationCentersPage } from '../services/evacuationService.js';
import { uiCenterStatusToAvailability } from '../utils/evacuationApiMap.js';
import { useListQueryParams, parsePageParam } from '../hooks/useListQueryParams.js';
import { ListArchiveTabs } from '../components/ListArchiveTabs.jsx';
import { useAuth } from '../contexts/AuthContext.jsx';
import { isSystemAdmin } from '../utils/rbac.js';
import { toUserFacingMessage } from '../utils/userFacingError.js';
import { ResetFiltersButton, listFilterResetPatch } from '../components/ResetFiltersButton.jsx';
import { BulkRecordActions } from '../components/BulkRecordActions.jsx';
import { usePageSelection } from '../hooks/usePageSelection.js';
import { Checkbox } from '../components/Checkbox.jsx';
import { findRouteRecord, useModalRoute } from '../hooks/useModalRoute.js';
import { RouteRecordStatus } from '../components/RouteRecordStatus.jsx';
import { mapPositionToLngLat } from '../data/seed/geo.js';

const loadCenterRoute = (id) => findRouteRecord(id, fetchEvacuationCentersPage, 'centers');

const QUERY_DEFS = {
  page: { key: 'page', default: 1, parse: parsePageParam },
  filter: { key: 'status', default: 'all' },
  view: { key: 'view', default: 'active' },
};

export function EvacuationCenters() {
  const { centers: contextCenters, incidents, saveCenter, deleteCenter, restoreCenter, setCenterStatus, bulkRecords, useMockData } = useAppData();
  const { user: authUser } = useAuth();
  const showArchiveTabs = isSystemAdmin(authUser?.role);
  const [params, setParams] = useListQueryParams(QUERY_DEFS);
  const [focus, setFocus] = useState(null);
  const [liveCenters, setLiveCenters] = useState([]);
  const [liveMeta, setLiveMeta] = useState(paginationMetaFromTotal(0, 1, TABLE_PAGE_SIZE));
  const [liveLoading, setLiveLoading] = useState(false);
  const [liveError, setLiveError] = useState(null);
  const [reloadToken, setReloadToken] = useState(0);
  const route = useModalRoute('/evacuation', [...liveCenters, ...contextCenters], useMockData ? null : loadCenterRoute);
  const viewingId = route.action === 'details' ? route.id : null;
  const editing = route.action === 'edit' ? route.record : null;

  const centers = useMockData ? contextCenters : liveCenters.length ? liveCenters : contextCenters;
  const active = incidents.filter((i) => isActiveIncident(i.status));
  const viewing = route.action === 'details' ? route.record : null;
  const setViewingId = (id) => id ? route.open('details', id) : route.close();

  useEffect(() => {
    if (useMockData) return;
    let cancelled = false;
    setLiveLoading(true);
    setLiveError(null);
    fetchEvacuationCentersPage({
      page: params.page,
      limit: TABLE_PAGE_SIZE,
      status: params.filter === 'all' ? undefined : uiCenterStatusToAvailability(params.filter),
      view: showArchiveTabs ? params.view : 'active',
    })
      .then((result) => {
        if (cancelled) return;
        setLiveCenters(result.centers);
        setLiveMeta(result.meta);
      })
      .catch((err) => {
        if (!cancelled) setLiveError(toUserFacingMessage(err) || 'Failed to load centers');
      })
      .finally(() => {
        if (!cancelled) setLiveLoading(false);
      });
    return () => {
      cancelled = true;
    };
  }, [useMockData, params.page, params.filter, params.view, showArchiveTabs, reloadToken]);

  const isCenterArchived = (c) => c.archived || c.recordStatus === 'archived';

  const mockFiltered = useMemo(
    () =>
      contextCenters
        .filter((c) => (params.view === 'archived' ? isCenterArchived(c) : !isCenterArchived(c)))
        .filter((c) => params.filter === 'all' || c.status === params.filter),
    [contextCenters, params.filter, params.view],
  );
  const mockPage = useMemo(() => slicePage(mockFiltered, params.page, TABLE_PAGE_SIZE), [mockFiltered, params.page]);

  const list = useMockData ? mockPage.rows : liveCenters;
  const bulkSelection = usePageSelection(list, `${params.page}|${params.filter}|${params.view}`);
  const listMeta = useMockData ? mockPage.meta : liveMeta;
  const mapCenters = centers.filter((center) => center.position).map((center) => ({
    id: center.id,
    label: center.name,
    coordinates: mapPositionToLngLat(center.position),
    kind: 'center',
  }));
  const nearest = (c) => (active.length ? Math.min(...active.map((i) => distance(i.position, c.position))) : null);
  const totalCap = centers.filter((c) => c.status !== 'unavailable').reduce((s, c) => s + c.capacity, 0);
  const totalOcc = centers.reduce((s, c) => s + c.occupants, 0);

  const openForm = (c) => {
    route.open(c ? 'edit' : 'create', c?.id);
  };

  const isArchivedView = params.view === 'archived';

  return (
    <div>
      <RouteRecordStatus route={route} />
      <PageHeader
        title="Evacuation Centers"
        description="Monitor capacity and availability of fire evacuation centers in and around Barangay 69."
        actions={
          !isArchivedView ? (
            <Button leftIcon={<PlusIcon className="h-4 w-4" />} onClick={() => openForm(null)}>
              Create center
            </Button>
          ) : null
        }
      />

      {showArchiveTabs && (
        <ListArchiveTabs
          value={params.view}
          onChange={(v) => setParams({ view: v, page: 1 })}
        />
      )}

      <div className="mb-4 grid grid-cols-2 gap-3 lg:grid-cols-4">
        <div className="panel p-3"><p className="eyebrow">Open capacity</p><p className="mt-1 text-2xl font-bold tabular-nums">{totalCap - totalOcc}</p><p className="text-xs text-neutral-text-muted">spaces available</p></div>
        <div className="panel p-3"><p className="eyebrow">Evacuees sheltered</p><p className="mt-1 text-2xl font-bold tabular-nums">{totalOcc}</p><p className="text-xs text-neutral-text-muted">across {centers.length} centers</p></div>
        <div className="panel p-3"><p className="eyebrow">Near capacity / full</p><p className="mt-1 text-2xl font-bold tabular-nums">{centers.filter((c) => c.status === 'near_capacity' || c.status === 'full').length}</p><p className="text-xs text-neutral-text-muted">need overflow planning</p></div>
        <div className="panel p-3"><p className="eyebrow">Unavailable</p><p className="mt-1 text-2xl font-bold tabular-nums">{centers.filter((c) => c.status === 'unavailable').length}</p><p className="text-xs text-neutral-text-muted">temporarily closed</p></div>
      </div>

      {liveError && <p className="mb-3 text-sm text-alert-critical-text">{liveError}</p>}

      <div className="mb-3 flex flex-wrap items-center gap-1.5" role="group" aria-label="Filter by status">
        {['all', ...Object.keys(centerStatusMeta)].map((s) => (
          <button key={s} type="button" aria-pressed={params.filter === s} onClick={() => setParams({ filter: s, page: 1 })} className={`chip ${params.filter === s ? 'border-neutral-active bg-neutral-active text-neutral-on-dark' : 'border-neutral-border bg-neutral-surface text-neutral-text-muted hover:bg-neutral-bg'}`}>
            {s === 'all' ? 'All' : centerStatusMeta[s].label}
            <span className="font-mono opacity-70">{s === 'all' ? contextCenters.length : contextCenters.filter((c) => c.status === s).length}</span>
          </button>
        ))}
        <ResetFiltersButton onClick={() => setParams(listFilterResetPatch(QUERY_DEFS))} />
      </div>

      <div className="grid grid-cols-1 gap-5 xl:grid-cols-[1fr_440px]">
        <div>
        {showArchiveTabs && <BulkRecordActions selection={bulkSelection} entity="centers" archived={isArchivedView} onApply={bulkRecords} onComplete={() => setReloadToken((n) => n + 1)} />}
        <ul className="grid grid-cols-1 gap-4 md:grid-cols-2">
          {!useMockData && liveLoading && Array.from({ length: 4 }, (_, i) =>
            <li key={i} className="panel overflow-hidden">
              <div className="aspect-[16/8] animate-pulse bg-neutral-border/60 motion-reduce:animate-none" />
              <ReadSkeleton rows={3} />
            </li>)}
          {!(!useMockData && liveLoading) && list.map((c) => {
            const d = nearest(c);
            return (
              <li key={c.id}>
                {showArchiveTabs && <div className="mb-2"><Checkbox label={`Select ${c.name}`} checked={bulkSelection.selectedIds.includes(c.id)} onChange={() => bulkSelection.toggle(c.id)} /></div>}
                <button type="button" onClick={() => setViewingId(c.id)} className="panel block w-full overflow-hidden text-left transition-colors hover:border-neutral-text-muted focus:outline-none focus-visible:ring-2 focus-visible:ring-neutral-border">
                  <div className="relative aspect-[16/8] bg-neutral-bg">
                    {c.photos[0] ? <img src={c.photos[0]} alt="" className="h-full w-full object-cover" /> : <div className="flex h-full items-center justify-center border-b border-dashed border-neutral-border"><ImageOffIcon className="h-6 w-6 text-neutral-text-muted" aria-hidden="true" /></div>}
                    <span className="absolute left-2 top-2"><StatusPill meta={centerStatusMeta[c.status]} /></span>
                  </div>
                  <div className="p-4">
                    <p className="font-semibold text-neutral-text">{c.name}</p>
                    <p className="mt-0.5 flex items-center gap-1 text-xs text-neutral-text-muted"><MapPinIcon className="h-3 w-3" aria-hidden="true" />{c.address}</p>
                    <CapacityBar occupants={c.occupants} capacity={c.capacity} className="mt-3" />
                    <div className="mt-3 flex items-center justify-between text-xs">
                      <span className="inline-flex items-center gap-1 text-neutral-text-muted"><FlameIcon className="h-3.5 w-3.5 text-primary" aria-hidden="true" />{d !== null ? `${formatMeters(d)} from nearest fire` : 'No active fires'}</span>
                      <span className="font-mono text-neutral-text-muted">Updated {timeAgo(c.lastUpdated)}</span>
                    </div>
                  </div>
                </button>
              </li>
            );
          })}
        </ul>
        <TablePagination
          page={listMeta.page}
          totalPages={listMeta.totalPages}
          total={listMeta.total}
          limit={TABLE_PAGE_SIZE}
          rowLabel="centers"
          loading={liveLoading}
          onPrevious={() => setParams({ page: Math.max(1, params.page - 1) })}
          onNext={() => setParams({ page: params.page + 1 })}
        />
        </div>
        <div className="xl:sticky xl:top-20 xl:h-[calc(100vh-7rem)]">
          <IncidentMap className="h-[420px] xl:h-full" mode="pins" points={mapCenters}
            onSelectPoint={setViewingId} focus={focus} ariaLabel="Evacuation center locations" />
        </div>
      </div>

      <CenterDetailDrawer
        center={viewing}
        nearestFireUnits={viewing ? nearest(viewing) : null}
        onClose={() => setViewingId(null)}
        onEdit={() => openForm(viewing)}
        onViewOnMap={() => { if (viewing?.position) setFocus({ coordinates: mapPositionToLngLat(viewing.position), key: Date.now() }); setViewingId(null); }}
        onStatus={(s) => viewing && setCenterStatus(viewing.id, s)}
        onSave={saveCenter}
        onDelete={!isArchivedView ? deleteCenter : undefined}
        onRestore={
          isArchivedView && showArchiveTabs
            ? async (id) => {
                await restoreCenter(id);
                setParams({ page: 1 });
              }
            : undefined
        }
        readOnly={isArchivedView}
      />
      <CenterFormDialog
        isOpen={route.action === 'create' || Boolean(editing)}
        onClose={route.close}
        center={editing}
        onSave={async (center) => {
          await saveCenter(center, Boolean(editing));
          setReloadToken((n) => n + 1);
        }}
      />
    </div>
  );
}
import { ReadSkeleton } from '../components/ReadSkeleton.jsx';
