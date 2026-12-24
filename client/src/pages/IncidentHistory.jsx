import { TableSkeleton } from '../components/ReadSkeleton.jsx';
import { useMemo, useState, useEffect } from 'react';
import { PlusIcon, DownloadIcon, EyeIcon, ArchiveIcon, RotateCcwIcon } from 'lucide-react';
import { PageHeader } from '../components/PageHeader.jsx';
import { Button } from '../components/Button.jsx';
import { Input } from '../components/Input.jsx';
import { Select } from '../components/Select.jsx';
import { Drawer } from '../components/Drawer.jsx';
import { StatusPill } from '../components/StatusPill.jsx';
import { ConfirmDialog } from '../components/ConfirmDialog.jsx';
import { IncidentMap } from '../components/map/IncidentMap.jsx';
import { FireChart } from '../components/charts/FireCharts.jsx';
import { CreateIncidentDialog } from '../components/history/CreateIncidentDialog.jsx';
import { ListArchiveTabs } from '../components/ListArchiveTabs.jsx';
import { useAppData } from '../contexts/AppDataContext.jsx';
import { useAuth } from '../contexts/AuthContext.jsx';
import { useToast } from '../components/ToastProvider.jsx';
import { historyLocations } from '../data/history.js';
import { severityMeta, incidentStatusMeta, INCIDENT_STAGES, incidentStatusMetaForHistoryRow } from '../utils/status.js';
import { formatDateTime, formatMinutes } from '../utils/time.js';
import { downloadFile, toCsv } from '../utils/analytics.js';
import { TABLE_PAGE_SIZE } from '../constants/pagination.js';
import { paginationMetaFromTotal, slicePage } from '../utils/clientPagination.js';
import { TablePagination } from '../components/TablePagination.jsx';
import { fetchHistoryIncidentsPage } from '../services/incidentService.js';
import { apiSeverityFromUi, UI_STATUS_TO_API_STATUSES } from '../utils/incidentApiMap.js';
import { useListQueryParams, parsePageParam } from '../hooks/useListQueryParams.js';
import { isSystemAdmin } from '../utils/rbac.js';
import { toUserFacingMessage } from '../utils/userFacingError.js';
import { ResetFiltersButton, listFilterResetPatch } from '../components/ResetFiltersButton.jsx';
import { BulkRecordActions } from '../components/BulkRecordActions.jsx';
import { usePageSelection } from '../hooks/usePageSelection.js';
import { Checkbox } from '../components/Checkbox.jsx';
import { findRouteRecord, useModalRoute } from '../hooks/useModalRoute.js';
import { RouteRecordStatus } from '../components/RouteRecordStatus.jsx';
import { mapPositionToLngLat } from '../data/seed/geo.js';

const loadHistoryRoute = (id) => findRouteRecord(id, fetchHistoryIncidentsPage, 'history');

const finalLabels = { resolved: 'Resolved', contained: 'Contained', false_alarm: 'False alarm' };

const HISTORY_QUERY = {
  page: { key: 'page', default: 1, parse: parsePageParam },
  from: { key: 'from', default: '' },
  to: { key: 'to', default: '' },
  severity: { key: 'severity', default: 'all' },
  status: { key: 'status', default: 'all' },
  location: { key: 'location', default: 'all' },
  team: { key: 'team', default: 'all' },
  view: { key: 'view', default: 'active' },
};

const STATUS_TO_API = {
  resolved: 'closed,resolved',
  contained: 'contained',
  false_alarm: 'rejected',
};

function resolveStatusesParam(statusFilter) {
  if (statusFilter === 'all') return undefined;
  if (STATUS_TO_API[statusFilter]) return STATUS_TO_API[statusFilter];
  if (UI_STATUS_TO_API_STATUSES[statusFilter]) return UI_STATUS_TO_API_STATUSES[statusFilter];
  return statusFilter;
}

function historyStatusLabel(row) {
  return incidentStatusMetaForHistoryRow(row).label;
}

function isRowArchived(row) {
  return Boolean(row.archived);
}

const statusFilterOptions = [
  { value: 'all', label: 'All statuses' },
  ...Object.entries(finalLabels).map(([value, label]) => ({ value, label })),
  ...INCIDENT_STAGES.filter((s) => !['resolved', 'contained'].includes(s)).map((s) => ({
    value: s,
    label: incidentStatusMeta[s].label,
  })),
];

function applyHistoryRowFilters(rows, params) {
  let result = rows;
  if (params.location !== 'all') {
    result = result.filter((h) => h.location === params.location);
  }
  if (params.status !== 'all' && STATUS_TO_API[params.status]) {
    result = result.filter((h) => h.finalStatus === params.status);
  } else if (params.status !== 'all' && UI_STATUS_TO_API_STATUSES[params.status]) {
    const allowed = UI_STATUS_TO_API_STATUSES[params.status].split(',');
    result = result.filter((h) => allowed.includes(h.apiStatus));
  }
  return result;
}

function historyFetchParams(params, teams, { page, limit, view }) {
  const teamRow = teams.find((t) => t.name === params.team);
  return {
    page,
    limit,
    from: params.from || undefined,
    to: params.to || undefined,
    severity: params.severity === 'all' ? undefined : apiSeverityFromUi(params.severity),
    teamId: params.team === 'all' ? undefined : teamRow?.id,
    statuses: resolveStatusesParam(params.status),
    search: params.location !== 'all' ? params.location : undefined,
    view,
  };
}

export function IncidentHistory() {
  const { history, teams, addHistory, archiveIncident, restoreIncident, bulkRecords, useMockData } = useAppData();
  const { user: authUser } = useAuth();
  const showArchiveTabs = isSystemAdmin(authUser?.role);
  const { addToast } = useToast();
  const [params, setParams] = useListQueryParams(HISTORY_QUERY);
  const [archiving, setArchiving] = useState(null);
  const [restoring, setRestoring] = useState(null);
  const [filterKey, setFilterKey] = useState(0);
  const [liveRows, setLiveRows] = useState([]);
  const [liveMeta, setLiveMeta] = useState(paginationMetaFromTotal(0, 1, TABLE_PAGE_SIZE));
  const [liveLoading, setLiveLoading] = useState(false);
  const [liveError, setLiveError] = useState(null);
  const [chartLiveRows, setChartLiveRows] = useState([]);
  const route = useModalRoute('/history', [...liveRows, ...history], useMockData ? null : loadHistoryRoute);
  const createOpen = route.action === 'create';
  const viewing = route.action === 'details' ? route.record : null;
  const setCreateOpen = (open) => open ? route.open('create') : route.close();
  const setViewing = (row) => row ? route.open('details', row.recordId ?? row.id) : route.close();

  const isArchivedView = params.view === 'archived';

  const filterDepsKey = `${params.from}|${params.to}|${params.severity}|${params.status}|${params.location}|${params.team}|${filterKey}`;

  useEffect(() => {
    if (useMockData) return;
    let cancelled = false;
    fetchHistoryIncidentsPage(historyFetchParams(params, teams, { page: 1, limit: 100, view: 'active' }))
      .then((result) => {
        if (cancelled) return;
        setChartLiveRows(applyHistoryRowFilters(result.history, params));
      })
      .catch(() => {
        if (!cancelled) setChartLiveRows([]);
      });
    return () => {
      cancelled = true;
    };
  }, [useMockData, teams, filterDepsKey]);

  useEffect(() => {
    if (useMockData) return;
    let cancelled = false;
    setLiveLoading(true);
    setLiveError(null);
    fetchHistoryIncidentsPage(
      historyFetchParams(params, teams, {
        page: params.page,
        limit: TABLE_PAGE_SIZE,
        view: showArchiveTabs ? params.view : 'active',
      }),
    )
      .then((result) => {
        if (cancelled) return;
        setLiveRows(applyHistoryRowFilters(result.history, params));
        setLiveMeta(result.meta);
      })
      .catch((err) => {
        if (!cancelled) setLiveError(toUserFacingMessage(err) || 'Failed to load history');
      })
      .finally(() => {
        if (!cancelled) setLiveLoading(false);
      });
    return () => {
      cancelled = true;
    };
  }, [useMockData, params.page, params.view, showArchiveTabs, teams, filterDepsKey]);

  const chartFiltered = useMemo(
    () =>
      history
        .filter((h) => !isRowArchived(h))
        .filter((h) => (!params.from || h.date >= params.from) && (!params.to || h.date <= `${params.to}T23:59`))
        .filter((h) => params.severity === 'all' || h.severity === params.severity)
        .filter((h) => {
          if (params.status === 'all') return true;
          if (STATUS_TO_API[params.status]) return h.finalStatus === params.status;
          if (UI_STATUS_TO_API_STATUSES[params.status]) {
            const allowed = UI_STATUS_TO_API_STATUSES[params.status].split(',');
            return h.apiStatus ? allowed.includes(h.apiStatus) : h.finalStatus === params.status;
          }
          return h.finalStatus === params.status;
        })
        .filter((h) => params.location === 'all' || h.location === params.location)
        .filter((h) => params.team === 'all' || h.teamName === params.team)
        .sort((a, b) => b.date.localeCompare(a.date)),
    [history, params.from, params.to, params.severity, params.status, params.location, params.team, filterKey],
  );

  const filtered = useMemo(
    () =>
      history
        .filter((h) => (isArchivedView ? isRowArchived(h) : !isRowArchived(h)))
        .filter((h) => (!params.from || h.date >= params.from) && (!params.to || h.date <= `${params.to}T23:59`))
        .filter((h) => params.severity === 'all' || h.severity === params.severity)
        .filter((h) => {
          if (params.status === 'all') return true;
          if (STATUS_TO_API[params.status]) return h.finalStatus === params.status;
          if (UI_STATUS_TO_API_STATUSES[params.status]) {
            const allowed = UI_STATUS_TO_API_STATUSES[params.status].split(',');
            return h.apiStatus ? allowed.includes(h.apiStatus) : h.finalStatus === params.status;
          }
          return h.finalStatus === params.status;
        })
        .filter((h) => params.location === 'all' || h.location === params.location)
        .filter((h) => params.team === 'all' || h.teamName === params.team)
        .sort((a, b) => b.date.localeCompare(a.date)),
    [history, params.from, params.to, params.severity, params.status, params.location, params.team, filterKey, isArchivedView],
  );
  const chartRecords = (useMockData ? chartFiltered : chartLiveRows).map((h) => ({ ...h, status: h.finalStatus }));
  const paged = useMemo(() => slicePage(filtered, params.page, TABLE_PAGE_SIZE), [filtered, params.page]);
  const rows = useMockData ? paged.rows : liveRows;
  const bulkSelection = usePageSelection(rows, `${params.page}|${params.view}|${filterDepsKey}`, (row) => row.recordId ?? row.id);
  const listMeta = useMockData ? paged.meta : liveMeta;
  const resetFilters = (patch) => setParams({ ...patch, page: 1 });

  const reload = () => setFilterKey((k) => k + 1);

  const exportCsv = () => {
    downloadFile(
      'errs-fire-incident-history.csv',
      toCsv(
        filtered.map((h) => ({
          'Incident ID': h.id,
          Date: h.date,
          Location: h.location,
          Severity: severityMeta[h.severity].label,
          'Response (min)': h.responseTimeMin,
          Team: h.teamName,
          'Resolution (min)': h.resolutionTimeMin,
          Status: historyStatusLabel(h),
          Cause: h.cause,
        })),
      ),
    );
    addToast({ type: 'success', message: `Exported ${filtered.length} fire incident records` });
  };

  const nextNumber = Math.max(...history.map((h) => Number(h.id.slice(-4))), 145) + 1;

  const recordIdFor = (row) => row.recordId ?? row.id;

  const activeLifecycleStatuses = ['dispatched', 'responding', 'on_scene', 'verified', 'submitted', 'under_review'];

  return (
    <div>
      <RouteRecordStatus route={route} />
      <PageHeader
        title="Fire Incident History"
        description="Search, review, and export fire incidents in Barangay 69 — all lifecycle statuses."
        actions={
          !isArchivedView ? (
            <>
              <Button variant="secondary" leftIcon={<DownloadIcon className="h-4 w-4" />} onClick={exportCsv} disabled={!filtered.length}>
                Export history
              </Button>
              <Button leftIcon={<PlusIcon className="h-4 w-4" />} onClick={() => setCreateOpen(true)}>
                Create fire incident
              </Button>
            </>
          ) : (
            <Button variant="secondary" leftIcon={<DownloadIcon className="h-4 w-4" />} onClick={exportCsv} disabled={!filtered.length}>
              Export history
            </Button>
          )
        }
      />

      <section className="panel mb-5 p-4" aria-label="Filters">
        <div key={filterKey} className="grid grid-cols-2 gap-3 md:grid-cols-3 xl:grid-cols-6">
          <Input label="From" type="date" value={params.from} onChange={(e) => resetFilters({ from: e.target.value })} />
          <Input label="To" type="date" value={params.to} onChange={(e) => resetFilters({ to: e.target.value })} />
          <Select label="Fire severity" value={params.severity} onChange={(v) => resetFilters({ severity: v })} options={[{ value: 'all', label: 'All' }, ...Object.keys(severityMeta).map((s) => ({ value: s, label: severityMeta[s].label }))]} />
          <Select label="Incident status" value={params.status} onChange={(v) => resetFilters({ status: v })} options={statusFilterOptions} />
          <Select label="Location" value={params.location} onChange={(v) => resetFilters({ location: v })} options={[{ value: 'all', label: 'All' }, ...historyLocations.map((l) => ({ value: l, label: l }))]} />
          <Select label="Response team" value={params.team} onChange={(v) => resetFilters({ team: v })} options={[{ value: 'all', label: 'All' }, ...teams.map((t) => ({ value: t.name, label: t.name }))]} />
        </div>
        <div className="mt-3 flex items-center justify-between gap-3 text-xs text-neutral-text-muted">
          <span>
            <span className="font-semibold text-neutral-text">{useMockData ? filtered.length : listMeta.total}</span> fire incidents
          </span>
          <ResetFiltersButton
            onClick={() => {
              setParams(listFilterResetPatch(HISTORY_QUERY));
              setFilterKey((k) => k + 1);
            }}
          />
        </div>
      </section>

      <div className="mb-5 grid grid-cols-1 gap-4 md:grid-cols-2 xl:grid-cols-3">
        <FireChart kind="byDate" records={chartRecords} mode="month" />
        <FireChart kind="bySeverity" records={chartRecords} mode="month" />
        <FireChart kind="byLocation" records={chartRecords} mode="month" />
        <FireChart kind="response" records={chartRecords} mode="month" />
        <FireChart kind="resolution" records={chartRecords} mode="month" className="xl:col-span-2" />
      </div>

      {showArchiveTabs && (
        <ListArchiveTabs value={params.view} onChange={(v) => setParams({ view: v, page: 1 })} />
      )}

      <div className="panel overflow-hidden">
        {showArchiveTabs && <div className="px-3 pt-3"><BulkRecordActions selection={bulkSelection} entity="incidents" archived={isArchivedView} onApply={bulkRecords} onComplete={reload} /></div>}
        <div className="overflow-x-auto">
          <table className="w-full min-w-[920px]">
            <caption className="sr-only">Fire incident history</caption>
            <thead className="border-b border-neutral-border bg-neutral-bg">
              <tr>
                {showArchiveTabs && <th scope="col" className="table-head">Select</th>}
                {['Incident ID', 'Date', 'Location', 'Fire Severity', 'Response Time', 'Assigned Team', 'Resolution Time', 'Status', ''].map((h) => (
                  <th key={h} scope="col" className="table-head">
                    {h}
                  </th>
                ))}
              </tr>
            </thead>
            <tbody className="divide-y divide-neutral-border">
              {(!useMockData && liveLoading) && <TableSkeleton columns={9 + (showArchiveTabs ? 1 : 0)} />}
              {!(!useMockData && liveLoading) && rows.map((h) => (
                <tr key={`${h.id}-${recordIdFor(h)}`} className="hover:bg-neutral-bg">
                  {showArchiveTabs && <td className="table-cell"><Checkbox label={<span className="sr-only">Select {h.id}</span>} checked={bulkSelection.selectedIds.includes(recordIdFor(h))} onChange={() => bulkSelection.toggle(recordIdFor(h))} /></td>}
                  <td className="table-cell font-mono text-xs font-semibold">{h.id}</td>
                  <td className="table-cell font-mono text-xs">{formatDateTime(h.date)}</td>
                  <td className="table-cell">{h.location}</td>
                  <td className="table-cell">
                    <StatusPill meta={severityMeta[h.severity]} />
                  </td>
                  <td className="table-cell font-mono text-xs">{formatMinutes(h.responseTimeMin)}</td>
                  <td className="table-cell">{h.teamName}</td>
                  <td className="table-cell font-mono text-xs">{formatMinutes(h.resolutionTimeMin)}</td>
                  <td className="table-cell">
                    <StatusPill meta={incidentStatusMetaForHistoryRow(h)} />
                  </td>
                  <td className="table-cell text-right">
                    <div className="flex justify-end gap-1">
                      <Button size="small" variant="tertiary" leftIcon={<EyeIcon className="h-3.5 w-3.5" />} onClick={() => setViewing(h)}>
                        Details
                      </Button>
                      {showArchiveTabs && isArchivedView ? (
                        <Button
                          size="small"
                          variant="tertiary"
                          iconOnly={<RotateCcwIcon className="h-4 w-4" />}
                          aria-label={`Restore ${h.id}`}
                          onClick={() => setRestoring(h)}
                        />
                      ) : null}
                      {showArchiveTabs && !isArchivedView ? (
                        <Button
                          size="small"
                          variant="tertiary"
                          iconOnly={<ArchiveIcon className="h-4 w-4" />}
                          aria-label={`Archive ${h.id}`}
                          onClick={() => setArchiving(h)}
                        />
                      ) : null}
                    </div>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
        {!rows.length && !liveLoading && <p className="py-12 text-center text-sm text-neutral-text-muted">No fire incidents match these filters.</p>}
        {liveError && !useMockData && <p className="py-4 text-center text-sm text-alert-critical-text">{liveError}</p>}
        <TablePagination
          page={listMeta.page}
          totalPages={listMeta.totalPages}
          total={listMeta.total}
          limit={TABLE_PAGE_SIZE}
          rowLabel="incidents"
          loading={liveLoading}
          onPrevious={() => setParams({ page: Math.max(1, params.page - 1) })}
          onNext={() => setParams({ page: params.page + 1 })}
        />
      </div>

      <Drawer isOpen={Boolean(viewing)} onClose={() => setViewing(null)} position="right" size="md">
        {viewing && (
          <div className="flex h-full flex-col bg-neutral-surface">
            <div className="border-b border-neutral-border p-5 pr-12">
              <p className="font-mono text-xs text-neutral-text-muted">{viewing.id}</p>
              <h2 className="text-xl font-bold text-neutral-text">{viewing.location}</h2>
              <div className="mt-2 flex gap-2">
                <StatusPill meta={severityMeta[viewing.severity]} />
                <StatusPill meta={incidentStatusMetaForHistoryRow(viewing)} />
              </div>
            </div>
            <div className="flex-1 space-y-4 overflow-y-auto p-5">
              <IncidentMap className="h-48" mode="pins" ariaLabel={`Location of ${viewing.id}`}
                points={viewing.position ? [{ id: viewing.id, label: viewing.location, severity: viewing.severity,
                  coordinates: mapPositionToLngLat(viewing.position) }] : []}
                focus={viewing.position ? { coordinates: mapPositionToLngLat(viewing.position), key: viewing.id } : null}
                dataMessage={!viewing.position ? 'This report has no valid map location.' : undefined} />
              <dl className="divide-y divide-neutral-border rounded-md border border-neutral-border text-sm">
                {[
                  ['Reported', formatDateTime(viewing.date)],
                  ['Cause', viewing.cause],
                  ['Response team', viewing.teamName],
                  ['Response time', formatMinutes(viewing.responseTimeMin)],
                  ['Resolution time', formatMinutes(viewing.resolutionTimeMin)],
                  ['Verified media', String(viewing.verifiedMedia)],
                ].map(([k, v]) => (
                  <div key={k} className="grid grid-cols-[140px_1fr] px-3 py-2.5">
                    <dt className="eyebrow pt-0.5">{k}</dt>
                    <dd className="text-neutral-text">{v}</dd>
                  </div>
                ))}
              </dl>
            </div>
            {showArchiveTabs && !isArchivedView && (
              <div className="border-t border-neutral-border p-4">
                <Button
                  variant="secondary"
                  className="w-full text-alert-critical-text"
                  leftIcon={<ArchiveIcon className="h-4 w-4" />}
                  onClick={() => {
                    setArchiving(viewing);
                    setViewing(null);
                  }}
                >
                  Archive incident
                </Button>
              </div>
            )}
            {showArchiveTabs && isArchivedView && (
              <div className="border-t border-neutral-border p-4">
                <Button
                  variant="secondary"
                  className="w-full"
                  leftIcon={<RotateCcwIcon className="h-4 w-4" />}
                  onClick={() => setRestoring(viewing)}
                >
                  Restore incident
                </Button>
              </div>
            )}
          </div>
        )}
      </Drawer>

      <ConfirmDialog
        isOpen={Boolean(archiving)}
        onClose={() => setArchiving(null)}
        onConfirm={async () => {
          if (!archiving) return;
          try {
            await archiveIncident(recordIdFor(archiving));
            setArchiving(null);
            reload();
          } catch {
            /* context */
          }
        }}
        title={`Archive ${archiving?.id ?? 'incident'}?`}
        description={
          archiving?.apiStatus && activeLifecycleStatuses.includes(archiving.apiStatus)
            ? 'This incident will be hidden from active lists. Any active team assignment will be cancelled and the team returned to available. Restore does not re-dispatch.'
            : 'This incident will be archived and hidden from active lists. You can restore it from the Archived tab.'
        }
        confirmLabel="Archive incident"
        destructive
      />
      <ConfirmDialog
        isOpen={Boolean(restoring)}
        onClose={() => setRestoring(null)}
        onConfirm={async () => {
          if (!restoring) return;
          try {
            await restoreIncident(recordIdFor(restoring));
            setViewing(null);
            reload();
          } catch {
            /* context */
          }
          setRestoring(null);
        }}
        title={`Restore ${restoring?.id ?? 'incident'}?`}
        description="The incident returns to history lists. Teams are not re-dispatched automatically."
        confirmLabel="Restore incident"
      />

      <CreateIncidentDialog
        isOpen={createOpen}
        onClose={() => setCreateOpen(false)}
        teamNames={teams.map((t) => t.name)}
        nextNumber={nextNumber}
        onCreate={async (item) => {
          await addHistory(item);
          if (useMockData) {
            addToast({ type: 'success', message: `${item.id} added to history` });
          }
          reload();
        }}
      />
    </div>
  );
}
