import { TableSkeleton } from '../components/ReadSkeleton.jsx';
import { useEffect, useMemo, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { ArrowDownWideNarrowIcon, ArrowUpWideNarrowIcon, ScrollTextIcon } from 'lucide-react';
import { PageHeader } from '../components/PageHeader.jsx';
import { Input } from '../components/Input.jsx';
import { Select } from '../components/Select.jsx';
import { Button } from '../components/Button.jsx';
import { Avatar } from '../components/Avatar.jsx';
import { TablePagination } from '../components/TablePagination.jsx';
import { useAppData } from '../contexts/AppDataContext.jsx';
import { TABLE_PAGE_SIZE } from '../constants/pagination.js';
import { paginationMetaFromTotal, slicePage } from '../utils/clientPagination.js';
import { fetchActivityLogsPage } from '../services/activityLogService.js';
import { useListQueryParams, parsePageParam } from '../hooks/useListQueryParams.js';
import { DeferredSearchField } from '../components/DeferredSearchField.jsx';
import { ResetFiltersButton, listFilterResetPatch } from '../components/ResetFiltersButton.jsx';
import { formatDateTime } from '../utils/time.js';
import { toUserFacingMessage } from '../utils/userFacingError.js';

const QUERY_DEFS = {
  page: { key: 'page', default: 1, parse: parsePageParam },
  query: { key: 'q', default: '' },
  user: { key: 'user', default: 'all' },
  module: { key: 'module', default: 'all' },
  action: { key: 'action', default: 'all' },
  date: { key: 'date', default: '' },
  sort: { key: 'sort', default: 'newest' },
};

export function ActivityLogs() {
  const navigate = useNavigate();
  const { logs: contextLogs, useMockData } = useAppData();
  const [params, setParams] = useListQueryParams(QUERY_DEFS);
  const [liveLogs, setLiveLogs] = useState([]);
  const [liveMeta, setLiveMeta] = useState(paginationMetaFromTotal(0, 1, TABLE_PAGE_SIZE));
  const [liveLoading, setLiveLoading] = useState(false);
  const [liveError, setLiveError] = useState(null);

  const newestFirst = params.sort !== 'oldest';

  useEffect(() => {
    if (useMockData) return;
    let cancelled = false;
    setLiveLoading(true);
    setLiveError(null);
    fetchActivityLogsPage({
      page: params.page,
      limit: TABLE_PAGE_SIZE,
      search: params.query.trim() || undefined,
      user: params.user,
      module: params.module,
      action: params.action,
      date: params.date || undefined,
    })
      .then((result) => {
        if (cancelled) return;
        const sorted = [...result.logs].sort((a, b) =>
          newestFirst ? b.timestamp.localeCompare(a.timestamp) : a.timestamp.localeCompare(b.timestamp),
        );
        setLiveLogs(sorted);
        setLiveMeta(result.meta);
      })
      .catch((err) => {
        if (!cancelled) setLiveError(toUserFacingMessage(err) || 'Failed to load logs');
      })
      .finally(() => {
        if (!cancelled) setLiveLoading(false);
      });
    return () => {
      cancelled = true;
    };
  }, [useMockData, params.page, params.query, params.user, params.module, params.action, params.date, newestFirst]);

  const mockList = useMemo(() => {
    const uniq = (arr) => Array.from(new Set(arr)).sort();
    const users = uniq(contextLogs.map((l) => l.userName));
    const modules = uniq(contextLogs.map((l) => l.module));
    const actions = uniq(contextLogs.map((l) => l.action));
    return {
      users,
      modules,
      actions,
      rows: contextLogs
        .filter((l) => `${l.userName} ${l.action} ${l.description} ${l.incidentId ?? ''}`.toLowerCase().includes(params.query.toLowerCase()))
        .filter((l) => params.user === 'all' || l.userName === params.user)
        .filter((l) => params.module === 'all' || l.module === params.module)
        .filter((l) => params.action === 'all' || l.action === params.action)
        .filter((l) => !params.date || l.timestamp.startsWith(params.date))
        .sort((a, b) => (newestFirst ? b.timestamp.localeCompare(a.timestamp) : a.timestamp.localeCompare(b.timestamp))),
    };
  }, [contextLogs, params, newestFirst]);

  const mockPage = useMemo(
    () => slicePage(mockList.rows, params.page, TABLE_PAGE_SIZE),
    [mockList.rows, params.page],
  );

  const rows = useMockData ? mockPage.rows : liveLogs;
  const listMeta = useMockData ? mockPage.meta : liveMeta;
  const listLoading = useMockData ? false : liveLoading;
  const listError = useMockData ? null : liveError;

  const opt = (items, all) => [{ value: 'all', label: all }, ...items.map((i) => ({ value: i, label: i }))];

  const resetPage = (patch) => setParams({ ...patch, page: 1 });

  return (
    <div>
      <PageHeader title="Activity Logs" description="Audit trail of every change made in ERRS — who did what, when, and to which fire incident." />
      <section className="panel mb-4 p-4" aria-label="Log filters">
        <div className="grid grid-cols-1 gap-3 md:grid-cols-2 xl:grid-cols-[1.5fr_1fr_1fr_1fr_1fr_auto_auto] xl:items-end">
          <DeferredSearchField
            label="Search"
            value={params.query}
            placeholder="User, action, description, incident ID"
            onSearch={(q) => resetPage({ query: q })}
          />
          <Select label="User" value={params.user} onChange={(v) => resetPage({ user: v })} options={opt(useMockData ? mockList.users : mockList.users.length ? mockList.users : contextLogs.map((l) => l.userName), 'All users')} searchable />
          <Select label="Module" value={params.module} onChange={(v) => resetPage({ module: v })} options={opt(useMockData ? mockList.modules : ['Incidents', 'Responders', 'Evacuation', 'Users', 'Teams', 'Auth', 'Reports'], 'All modules')} />
          <Select label="Action" value={params.action} onChange={(v) => resetPage({ action: v })} options={opt(useMockData ? mockList.actions : [], 'All actions')} searchable />
          <Input label="Date" type="date" value={params.date} onChange={(e) => resetPage({ date: e.target.value })} />
          <Button
            variant="secondary"
            leftIcon={newestFirst ? <ArrowDownWideNarrowIcon className="h-4 w-4" /> : <ArrowUpWideNarrowIcon className="h-4 w-4" />}
            onClick={() => setParams({ sort: newestFirst ? 'oldest' : 'newest', page: 1 })}
            aria-label={`Sort by ${newestFirst ? 'oldest' : 'newest'} first`}
          >
            {newestFirst ? 'Newest' : 'Oldest'}
          </Button>
          <ResetFiltersButton onClick={() => setParams(listFilterResetPatch(QUERY_DEFS))} />
        </div>
      </section>

      <div className="panel overflow-hidden">
        {listError && (
          <p className="border-b border-neutral-border bg-alert-critical-bg px-4 py-2 text-sm text-alert-critical-text">{listError}</p>
        )}
        <div className="overflow-x-auto">
          <table className="w-full min-w-[900px]">
            <caption className="sr-only">Activity log entries</caption>
            <thead className="border-b border-neutral-border bg-neutral-bg">
              <tr>
                {['Date / Time', 'User', 'Action', 'Module', 'Related Incident', 'Description'].map((h) => (
                  <th key={h} scope="col" className="table-head">{h}</th>
                ))}
              </tr>
            </thead>
            <tbody className="divide-y divide-neutral-border">
              {(listLoading) && <TableSkeleton columns={6} />}
              {!(listLoading) && rows.map((l) => (
                <tr key={l.id} className="hover:bg-neutral-bg">
                  <td className="table-cell whitespace-nowrap font-mono text-xs">{formatDateTime(l.timestamp)}</td>
                  <td className="table-cell">
                    <div className="flex items-center gap-2">
                      <Avatar name={l.userName} alt={l.userName} size="xs" />
                      <span className="whitespace-nowrap text-sm">{l.userName}</span>
                    </div>
                  </td>
                  <td className="table-cell font-medium">{l.action}</td>
                  <td className="table-cell"><span className="rounded border border-neutral-border bg-neutral-surface px-1.5 py-0.5 font-mono text-[11px] text-neutral-text-muted">{l.module}</span></td>
                  <td className="table-cell">
                    {l.incidentId ? (
                      <button type="button" onClick={() => navigate(`/incidents?id=${l.incidentId}`)} className="font-mono text-xs font-semibold text-neutral-text underline-offset-2 hover:underline">{l.incidentCode ?? l.incidentId}</button>
                    ) : (
                      <span className="text-neutral-text-muted">—</span>
                    )}
                  </td>
                  <td className="table-cell max-w-md text-sm text-neutral-text-muted">{l.description}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
        {!rows.length && !listLoading && (
          <div className="flex flex-col items-center py-14 text-center">
            <ScrollTextIcon className="h-6 w-6 text-neutral-text-muted" aria-hidden="true" />
            <p className="mt-2 text-sm font-medium text-neutral-text">No log entries match these filters</p>
          </div>
        )}
        <TablePagination
          page={listMeta.page}
          totalPages={listMeta.totalPages}
          total={listMeta.total}
          limit={TABLE_PAGE_SIZE}
          rowLabel="entries"
          loading={listLoading}
          onPrevious={() => setParams({ page: Math.max(1, params.page - 1) })}
          onNext={() => setParams({ page: params.page + 1 })}
        />
        <p className="px-4 pb-2 font-mono text-[11px] text-neutral-text-muted">Logs are retained for 5 years and cannot be edited</p>
      </div>
    </div>
  );
}
