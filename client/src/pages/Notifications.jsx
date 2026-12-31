import { useEffect, useMemo, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { CheckCheckIcon, BellOffIcon } from 'lucide-react';
import { PageHeader } from '../components/PageHeader.jsx';
import { Button } from '../components/Button.jsx';
import { NotificationItem } from '../components/NotificationItem.jsx';
import { TablePagination } from '../components/TablePagination.jsx';
import { useAppData } from '../contexts/AppDataContext.jsx';
import { TABLE_PAGE_SIZE } from '../constants/pagination.js';
import { paginationMetaFromTotal, slicePage } from '../utils/clientPagination.js';
import { fetchNotificationsPage } from '../services/notificationService.js';
import { useListQueryParams, parsePageParam } from '../hooks/useListQueryParams.js';
import { toUserFacingMessage } from '../utils/userFacingError.js';
import { ResetFiltersButton, listFilterResetPatch } from '../components/ResetFiltersButton.jsx';
import { enableWebPush, disableWebPush } from '../services/webPush.js';

const groups = {
  incidents: ['new_incident', 'verified', 'status_changed', 'contained', 'resolved'],
  responders: ['dispatched', 'accepted', 'arrived', 'route_changed', 'gps_update', 'reinforcement_requested', 'reinforcement_assigned', 'reinforcement_reviewed', 'reinforcement_declined'],
  evacuation: ['center_status'],
};

const labels = { all: 'All', unread: 'Unread', incidents: 'Fire incidents', responders: 'Responders', evacuation: 'Evacuation centers' };

const QUERY_DEFS = {
  page: { key: 'page', default: 1, parse: parsePageParam },
  filter: { key: 'filter', default: 'all' },
};

export function Notifications() {
  const navigate = useNavigate();
  const { notifications: contextNotifications, unreadCount, markRead, markAllRead, useMockData } = useAppData();
  const [params, setParams] = useListQueryParams(QUERY_DEFS);
  const [liveRows, setLiveRows] = useState([]);
  const [liveMeta, setLiveMeta] = useState(paginationMetaFromTotal(0, 1, TABLE_PAGE_SIZE));
  const [liveLoading, setLiveLoading] = useState(false);
  const [liveError, setLiveError] = useState(null);
  const [pushMessage, setPushMessage] = useState('');
  const [pushEnabled, setPushEnabled] = useState(() => Boolean(window.localStorage.getItem('firewatch_push_token')));
  const [pushRefresh, setPushRefresh] = useState(0);

  useEffect(() => {
    const refresh = () => setPushRefresh((value) => value + 1);
    window.addEventListener('firewatch:push', refresh);
    return () => window.removeEventListener('firewatch:push', refresh);
  }, []);

  const match = (type, read, f) =>
    f === 'all' ? true : f === 'unread' ? !read : groups[f].includes(type);

  useEffect(() => {
    if (useMockData) return;
    let cancelled = false;
    setLiveLoading(true);
    setLiveError(null);
    fetchNotificationsPage({
      page: params.page,
      limit: TABLE_PAGE_SIZE,
      filter: params.filter,
    })
      .then((result) => {
        if (cancelled) return;
        setLiveRows(result.notifications);
        setLiveMeta(result.meta);
      })
      .catch((err) => {
        if (!cancelled) setLiveError(toUserFacingMessage(err) || 'Failed to load notifications');
      })
      .finally(() => {
        if (!cancelled) setLiveLoading(false);
      });
    return () => {
      cancelled = true;
    };
  }, [useMockData, params.page, params.filter, pushRefresh]);

  const mockFiltered = useMemo(
    () => contextNotifications.filter((n) => match(n.type, n.read, params.filter)),
    [contextNotifications, params.filter],
  );
  const mockPage = useMemo(() => slicePage(mockFiltered, params.page, TABLE_PAGE_SIZE), [mockFiltered, params.page]);

  const list = useMockData ? mockPage.rows : liveRows;
  const listMeta = useMockData ? mockPage.meta : liveMeta;
  const listTotal = useMockData ? mockFiltered.length : listMeta.total;

  return (
    <div className="mx-auto max-w-4xl">
      <PageHeader
        title="Notifications"
        description="Real-time alerts for fire incidents, responder movement, and evacuation centers."
        actions={<Button variant="secondary" leftIcon={<CheckCheckIcon className="h-4 w-4" />} disabled={!unreadCount} onClick={markAllRead}>Mark all as read</Button>}
      />
      {!useMockData && <div className="mb-3 flex items-center gap-3">
        <Button variant="secondary" onClick={async () => {
          try {
            if (pushEnabled) {
              await disableWebPush();
              setPushEnabled(false);
              setPushMessage('Browser notifications disabled.');
            } else {
              await enableWebPush();
              setPushEnabled(true);
              setPushMessage('Browser notifications enabled.');
            }
          }
          catch (error) { setPushMessage(error.message || 'Browser notifications unavailable.'); }
        }}>{pushEnabled ? 'Disable browser notifications' : 'Enable browser notifications'}</Button>
        {pushMessage && <p role="status" className="text-sm text-neutral-text-muted">{pushMessage}</p>}
      </div>}
      {liveError && <p className="mb-3 text-sm text-alert-critical-text">{liveError}</p>}
      <div className="mb-3 flex flex-wrap items-center gap-1.5" role="group" aria-label="Filter notifications">
        {Object.keys(labels).map((f) => (
          <button
            key={f}
            type="button"
            aria-pressed={params.filter === f}
            onClick={() => setParams({ filter: f, page: 1 })}
            className={`chip ${params.filter === f ? 'border-neutral-active bg-neutral-active text-neutral-on-dark' : 'border-neutral-border bg-neutral-surface text-neutral-text-muted hover:bg-neutral-bg'}`}
          >
            {labels[f]}
            <span className="font-mono opacity-70">
              {useMockData ? contextNotifications.filter((n) => match(n.type, n.read, f)).length : params.filter === f ? listTotal : '—'}
            </span>
          </button>
        ))}
        <ResetFiltersButton onClick={() => setParams(listFilterResetPatch(QUERY_DEFS))} />
      </div>
      <div className="panel overflow-hidden">
        {!useMockData && liveLoading ? <ReadSkeleton /> : list.length ? (
          <ul className="divide-y divide-neutral-border">
            {list.map((n) => (
              <li key={n.id}>
                <NotificationItem
                  notification={n}
                  onOpen={() => {
                    markRead(n.id);
                    navigate(n.incidentId ? `/incidents?id=${n.incidentId}` : '/evacuation');
                  }}
                  onMarkRead={() => markRead(n.id)}
                />
              </li>
            ))}
          </ul>
        ) : (
          <div className="flex flex-col items-center py-16 text-center">
            <BellOffIcon className="h-6 w-6 text-neutral-text-muted" aria-hidden="true" />
            <p className="mt-2 text-sm font-medium text-neutral-text">You’re all caught up</p>
            <p className="text-xs text-neutral-text-muted">New fire alerts will appear here in real time.</p>
          </div>
        )}
        <TablePagination
          page={listMeta.page}
          totalPages={listMeta.totalPages}
          total={listMeta.total}
          limit={TABLE_PAGE_SIZE}
          rowLabel="notifications"
          loading={liveLoading}
          onPrevious={() => setParams({ page: Math.max(1, params.page - 1) })}
          onNext={() => setParams({ page: params.page + 1 })}
        />
      </div>
    </div>
  );
}
import { ReadSkeleton } from '../components/ReadSkeleton.jsx';
