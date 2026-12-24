import { TableSkeleton } from '../components/ReadSkeleton.jsx';
import { useEffect, useMemo, useState } from 'react';
import { useScreenInit } from '../useScreenInit.js';
import { useSearchParams } from 'react-router-dom';
import { EyeIcon, InboxIcon } from 'lucide-react';
import { PageHeader } from '../components/PageHeader.jsx';
import { Select } from '../components/Select.jsx';
import { Drawer } from '../components/Drawer.jsx';
import { StatusPill } from '../components/StatusPill.jsx';
import { IncidentDetailPanel } from '../components/incidents/IncidentDetailPanel.jsx';
import { useAppData } from '../contexts/AppDataContext.jsx';
import { useMediaQuery } from '../hooks/useMediaQuery.js';
import { INCIDENT_STAGES, incidentStatusMeta, severityMeta, severityOrder } from '../utils/status.js';
import { formatMinutes, formatTime, timeAgo } from '../utils/time.js';
import { incidentLabel } from '../utils/incidentDisplay.js';
import { apiSeverityFromUi, UI_STATUS_TO_API_STATUSES } from '../utils/incidentApiMap.js';
import { fetchIncidentsPage, loadIncidentWithTimeline } from '../services/incidentService.js';
import { TABLE_PAGE_SIZE } from '../constants/pagination.js';
import { TablePagination } from '../components/TablePagination.jsx';
import { paginationMetaFromTotal, slicePage } from '../utils/clientPagination.js';
import { useListQueryParams, parsePageParam } from '../hooks/useListQueryParams.js';
import { DeferredSearchField } from '../components/DeferredSearchField.jsx';
import { ResetFiltersButton, listFilterResetPatch } from '../components/ResetFiltersButton.jsx';
import { toUserFacingMessage } from '../utils/userFacingError.js';
import { BulkRecordActions } from '../components/BulkRecordActions.jsx';
import { usePageSelection } from '../hooks/usePageSelection.js';
import { Checkbox } from '../components/Checkbox.jsx';
import { useAuth } from '../contexts/AuthContext.jsx';
import { isSystemAdmin } from '../utils/rbac.js';
import { useModalRoute } from '../hooks/useModalRoute.js';
import { RouteRecordStatus } from '../components/RouteRecordStatus.jsx';

const LIST_PAGE_SIZE = TABLE_PAGE_SIZE;

const INCIDENT_LIST_QUERY = {
  page: { key: 'page', default: 1, parse: parsePageParam },
  query: { key: 'q', default: '' },
  statusFilter: { key: 'stage', default: 'all' },
  severity: { key: 'severity', default: 'all' },
};

export function ManageIncidents() {
  const {
    incidents: contextIncidents,
    teams,
    useMockData,
    hydrateIncident,
    incidentsVersion,
    bulkRecords,
  } = useAppData();
  const { user: authUser } = useAuth();
  const canBulkArchive = isSystemAdmin(authUser?.role);
  const [searchParams, setSearchParams] = useSearchParams();
  const [listParams, setListParams] = useListQueryParams(INCIDENT_LIST_QUERY);
  const { page, query, statusFilter, severity } = listParams;

  const [liveIncidents, setLiveIncidents] = useState([]);
  const route = useModalRoute('/incidents', [...contextIncidents, ...liveIncidents], useMockData ? null : loadIncidentWithTimeline);
  const [liveMeta, setLiveMeta] = useState({ page: 1, limit: LIST_PAGE_SIZE, total: 0, totalPages: 0 });
  const [liveLoading, setLiveLoading] = useState(false);
  const [liveError, setLiveError] = useState(null);
  const [reloadToken, setReloadToken] = useState(0);
  const incidents = useMockData ? contextIncidents : liveIncidents;
  const incidentsLoading = useMockData ? false : liveLoading;
  const incidentsError = useMockData ? null : liveError;
  const incidentsMeta = useMockData
    ? paginationMetaFromTotal(
        incidents.filter((i) => statusFilter === 'all' || i.status === statusFilter)
          .filter((i) => severity === 'all' || i.severity === severity)
          .filter((i) =>
            `${i.incidentCode} ${i.id} ${i.location} ${i.landmark}`.toLowerCase().includes(query.toLowerCase()),
          ).length,
        page,
        LIST_PAGE_SIZE,
      )
    : liveMeta;
  const isWide = useMediaQuery('(min-width: 1280px)');
  const screenInit = useScreenInit();

  useEffect(() => {
    if (screenInit.incidentId && !searchParams.get('id')) {
      setSearchParams(
        (prev) => {
          const next = new URLSearchParams(prev);
          next.set('id', screenInit.incidentId);
          return next;
        },
        { replace: true },
      );
    }
    // Magic Pattern canvas deep-link; apply once on mount.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  useEffect(() => {
    if (useMockData) return;
    let cancelled = false;
    const apiSeverity = severity === 'all' ? undefined : apiSeverityFromUi(severity);
    const statuses = statusFilter === 'all' ? undefined : UI_STATUS_TO_API_STATUSES[statusFilter];
    setLiveLoading(true);
    setLiveError(null);
    fetchIncidentsPage({
      page,
      limit: LIST_PAGE_SIZE,
      search: query.trim() || undefined,
      severity: apiSeverity,
      statuses,
    })
      .then((result) => {
        if (cancelled) return;
        setLiveIncidents(result.incidents);
        setLiveMeta(result.meta);
      })
      .catch((err) => {
        if (cancelled) return;
        setLiveError(toUserFacingMessage(err) || 'Failed to load incidents');
      })
      .finally(() => {
        if (!cancelled) setLiveLoading(false);
      });
    return () => {
      cancelled = true;
    };
  }, [useMockData, page, statusFilter, severity, query, incidentsVersion, reloadToken]);

  const selectedId = route.action === 'details' ? route.id : searchParams.get('id');
  const tabParam = searchParams.get('tab') ?? 'overview';
  const selected = useMemo(() => {
    if (!selectedId) return null;
    const hydrated = contextIncidents.find((i) => i.id === selectedId);
    const row = incidents.find((i) => i.id === selectedId);
    return hydrated ?? row ?? route.record ?? null;
  }, [selectedId, contextIncidents, incidents, route.record]);

  useEffect(() => {
    if (useMockData || !selectedId) return;
    if (!route.action) hydrateIncident(selectedId).catch(() => {});
  }, [selectedId, useMockData, hydrateIncident, route.action]);

  useEffect(() => {
    if (useMockData || !selectedId) return;
    const hydrated = contextIncidents.find((i) => i.id === selectedId);
    if (!hydrated) return;
    setLiveIncidents((prev) => prev.map((i) => (i.id === selectedId ? hydrated : i)));
  }, [contextIncidents, selectedId, useMockData]);

  const filtered = useMemo(() => {
    if (!useMockData) {
      return [...incidents].sort(
        (a, b) =>
          Number(a.status === 'resolved') - Number(b.status === 'resolved') ||
          severityOrder[a.severity] - severityOrder[b.severity],
      );
    }
    const rows = incidents
      .filter((i) => statusFilter === 'all' || i.status === statusFilter)
      .filter((i) => severity === 'all' || i.severity === severity)
      .filter((i) => `${i.incidentCode} ${i.id} ${i.location} ${i.landmark}`.toLowerCase().includes(query.toLowerCase()))
      .sort(
        (a, b) =>
          Number(a.status === 'resolved') - Number(b.status === 'resolved') ||
          severityOrder[a.severity] - severityOrder[b.severity],
      );
    return slicePage(rows, page, LIST_PAGE_SIZE).rows;
  }, [incidents, statusFilter, severity, query, useMockData, page]);
  const bulkSelection = usePageSelection(filtered, `${page}|${query}|${statusFilter}|${severity}`);

  const select = (id) => {
    if (id) {
      route.open('details', id);
      return;
    }
    if (route.action === 'details') {
      route.close();
      return;
    }
    setSearchParams((prev) => {
      const next = new URLSearchParams(prev);
      if (id) next.set('id', id);
      else next.delete('id');
      return next;
    });
  };

  const table = (
    <div className="panel overflow-hidden">
      {canBulkArchive && (
        <div className="px-3 pt-3">
          <BulkRecordActions selection={bulkSelection} entity="incidents" archived={false} onApply={bulkRecords} onComplete={() => { select(null); setReloadToken((n) => n + 1); }} />
        </div>
      )}
      {incidentsError && (
        <div className="border-b border-alert-critical-border bg-alert-critical-bg px-4 py-3 text-sm text-alert-critical-text" role="alert">
          {incidentsError}
        </div>
      )}
      <div className="overflow-x-auto">
        <table className="w-full min-w-[980px]">
          <caption className="sr-only">Fire incident queue</caption>
          <thead className="border-b border-neutral-border bg-neutral-bg">
            <tr>
              {canBulkArchive && <th scope="col" className="table-head">Select</th>}
              <th scope="col" className="table-head">Incident ID</th>
              <th scope="col" className="table-head">Location</th>
              <th scope="col" className="table-head">Severity</th>
              <th scope="col" className="table-head">Reported</th>
              <th scope="col" className="table-head">Status</th>
              <th scope="col" className="table-head">Assigned Team</th>
              <th scope="col" className="table-head">Response</th>
              <th scope="col" className="table-head">Last Update</th>
              <th scope="col" className="table-head text-right">Actions</th>
            </tr>
          </thead>
          <tbody className="divide-y divide-neutral-border">
              {(incidentsLoading) && <TableSkeleton columns={8 + (canBulkArchive ? 1 : 0)} />}
            {!(incidentsLoading) && filtered.map((inc) => {
              const assignedTeams = teams.filter((t) => (inc.assignedTeamIds ?? [inc.assignedTeamId]).includes(t.id));
              const hasReinforcementRequest = (inc.assignments ?? []).some((assignment) => assignment.reinforcementRequested);
              const isSel = inc.id === selectedId;
              return (
                <tr
                  key={inc.id}
                  onClick={() => select(inc.id)}
                  className={`cursor-pointer ${isSel ? 'bg-neutral-bg' : 'hover:bg-neutral-bg'} ${inc.status === 'resolved' ? 'text-neutral-text-muted' : ''}`}
                >
                  {canBulkArchive && <td className="table-cell" onClick={(event) => event.stopPropagation()}><Checkbox label={<span className="sr-only">Select {inc.incidentCode}</span>} checked={bulkSelection.selectedIds.includes(inc.id)} onChange={() => bulkSelection.toggle(inc.id)} /></td>}
                  <td className="table-cell">
                    <span className={`font-mono text-xs font-semibold ${isSel ? 'text-neutral-text' : 'text-neutral-text-muted'}`}>{incidentLabel(inc)}</span>
                    {inc.dispatchFailed && <span className="mt-0.5 block text-[11px] font-semibold text-alert-critical-text">Dispatch failed</span>}
                  </td>
                  <td className="table-cell max-w-[220px]">
                    <p className="truncate font-medium">{inc.location}</p>
                    <p className="truncate text-xs text-neutral-text-muted">{inc.landmark}</p>
                  </td>
                  <td className="table-cell"><StatusPill meta={severityMeta[inc.severity]} pulse={inc.severity === 'critical' && inc.status !== 'resolved'} /></td>
                  <td className="table-cell font-mono text-xs">{formatTime(inc.reportedAt)}</td>
                  <td className="table-cell"><StatusPill meta={incidentStatusMeta[inc.status]} /></td>
                  <td className="table-cell text-sm">
                    {assignedTeams.length ? assignedTeams.map((team) => team.name).join(', ') : <span className="text-alert-critical-text">Unassigned</span>}
                    {hasReinforcementRequest && <span className="mt-0.5 block text-xs font-semibold text-alert-medium-text">Reinforcement requested</span>}
                  </td>
                  <td className="table-cell font-mono text-xs">{formatMinutes(inc.responseTimeMin)}</td>
                  <td className="table-cell font-mono text-xs text-neutral-text-muted">{timeAgo(inc.lastUpdate)}</td>
                  <td className="table-cell text-right">
                    <button
                      type="button"
                      onClick={(e) => {
                        e.stopPropagation();
                        select(inc.id);
                      }}
                      className="inline-flex items-center gap-1 rounded-md border border-neutral-border px-2 py-1 text-xs font-medium text-neutral-text hover:bg-neutral-surface"
                      aria-label={`View ${incidentLabel(inc)}`}
                    >
                      <EyeIcon className="h-3.5 w-3.5" /> View
                    </button>
                  </td>
                </tr>
              );
            })}
          </tbody>
        </table>
      </div>
      {!filtered.length && !incidentsLoading && (
        <div className="flex flex-col items-center py-14 text-center">
          <InboxIcon className="h-6 w-6 text-neutral-text-muted" aria-hidden="true" />
          <p className="mt-2 text-sm font-medium text-neutral-text">No fire incidents match these filters</p>
          <button type="button" className="mt-1 text-xs font-semibold text-neutral-text-muted hover:underline" onClick={() => setListParams({ statusFilter: 'all', query: '', severity: 'all', page: 1 })}>
            Clear filters
          </button>
        </div>
      )}
      <TablePagination
        page={incidentsMeta.page}
        totalPages={incidentsMeta.totalPages}
        total={incidentsMeta.total}
        limit={incidentsMeta.limit ?? LIST_PAGE_SIZE}
        rowLabel="incidents"
        loading={incidentsLoading}
        onPrevious={() => setListParams({ page: Math.max(1, page - 1) })}
        onNext={() => setListParams({ page: page + 1 })}
      />
    </div>
  );

  const stageCounts = useMemo(() => {
    if (!useMockData) {
      return { all: incidentsMeta.total };
    }
    const counts = { all: incidents.length };
    INCIDENT_STAGES.forEach((s) => {
      counts[s] = incidents.filter((i) => i.status === s).length;
    });
    return counts;
  }, [incidents, incidentsMeta.total, useMockData]);

  return (
    <div>
      <RouteRecordStatus route={route} />
      <PageHeader
        title="Manage Fire Incidents"
        description="Triage, dispatch, and track every fire incident from report to resolution."
      />

      <div className="mb-4 flex flex-col gap-3">
        <div className="flex flex-wrap gap-1.5" role="group" aria-label="Filter by status">
          {['all', ...INCIDENT_STAGES].map((s) => {
            const count = s === 'all' ? stageCounts.all : useMockData ? stageCounts[s] : '—';
            const active = statusFilter === s;
            const Icon = s === 'all' ? null : incidentStatusMeta[s].icon;
            return (
              <button
                key={s}
                type="button"
                aria-pressed={active}
                onClick={() => setListParams({ statusFilter: s, page: 1 })}
                className={`chip ${active ? 'border-neutral-active bg-neutral-active text-neutral-on-dark' : 'border-neutral-border bg-neutral-surface text-neutral-text-muted hover:bg-neutral-bg'}`}
              >
                {Icon && <Icon className="h-3.5 w-3.5" aria-hidden="true" />}
                {s === 'all' ? 'All' : incidentStatusMeta[s].label}
                <span className={`font-mono ${active ? 'text-neutral-on-dark' : 'text-neutral-text-muted'}`}>{count}</span>
              </button>
            );
          })}
        </div>
        <div className="flex flex-col gap-2 sm:flex-row sm:items-end">
          <DeferredSearchField
            className="flex-1"
            value={query}
            placeholder="Search by ID, street, or landmark"
            aria-label="Search incidents"
            onSearch={(q) => setListParams({ query: q, page: 1 })}
          />
          <div className="sm:w-52">
            <Select
              value={severity}
              onChange={(v) => setListParams({ severity: v, page: 1 })}
              options={[{ value: 'all', label: 'All severities' }, ...Object.keys(severityMeta).map((s) => ({ value: s, label: severityMeta[s].label }))]}
            />
          </div>
          <ResetFiltersButton onClick={() => setListParams(listFilterResetPatch(INCIDENT_LIST_QUERY))} />
        </div>
      </div>

      <div className="flex gap-5">
        <div className="min-w-0 flex-1">{table}</div>
        {isWide && selected && (
          <aside className="sticky top-20 h-[calc(100vh-6rem)] w-[460px] shrink-0 overflow-hidden rounded-lg border border-neutral-border" aria-label="Incident details">
            <IncidentDetailPanel key={selected.id} incident={selected} initialTab={tabParam} onClose={() => select(null)} />
          </aside>
        )}
      </div>

      {!isWide && (
        <Drawer isOpen={Boolean(selected)} onClose={() => select(null)} position="right" size="lg">
          {selected && <IncidentDetailPanel key={selected.id} incident={selected} initialTab={tabParam} onClose={() => select(null)} />}
        </Drawer>
      )}
    </div>
  );
}
