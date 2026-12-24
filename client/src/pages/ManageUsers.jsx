import { TableSkeleton } from '../components/ReadSkeleton.jsx';
import { useEffect, useMemo, useState } from 'react';
import { PlusIcon, PencilIcon, TrashIcon, BanIcon, CircleCheckIcon, RotateCcwIcon } from 'lucide-react';
import { PageHeader } from '../components/PageHeader.jsx';
import { Button } from '../components/Button.jsx';
import { Avatar } from '../components/Avatar.jsx';
import { StatusPill } from '../components/StatusPill.jsx';
import { ConfirmDialog } from '../components/ConfirmDialog.jsx';
import { UserFormDialog, roles } from '../components/users/UserFormDialog.jsx';
import { TablePagination } from '../components/TablePagination.jsx';
import { useAppData } from '../contexts/AppDataContext.jsx';
import { useToast } from '../components/ToastProvider.jsx';
import { accountStatusMeta } from '../utils/status.js';
import { timeAgo } from '../utils/time.js';
import { TABLE_PAGE_SIZE } from '../constants/pagination.js';
import { paginationMetaFromTotal, slicePage } from '../utils/clientPagination.js';
import { fetchUsersPage } from '../services/userService.js';
import { uiDisplayRoleToApi } from '../utils/userApiMap.js';
import { useListQueryParams, parsePageParam } from '../hooks/useListQueryParams.js';
import { SuggestionField } from '../components/SuggestionField.jsx';
import { ResetFiltersButton, listFilterResetPatch } from '../components/ResetFiltersButton.jsx';
import { ListArchiveTabs } from '../components/ListArchiveTabs.jsx';
import { useAuth } from '../contexts/AuthContext.jsx';
import { isSystemAdmin } from '../utils/rbac.js';
import { toUserFacingMessage } from '../utils/userFacingError.js';
import { BulkRecordActions } from '../components/BulkRecordActions.jsx';
import { usePageSelection } from '../hooks/usePageSelection.js';
import { Checkbox } from '../components/Checkbox.jsx';
import { findRouteRecord, useModalRoute } from '../hooks/useModalRoute.js';
import { RouteRecordStatus } from '../components/RouteRecordStatus.jsx';

const loadUserRoute = (id) => findRouteRecord(id, fetchUsersPage, 'users');

const USER_LIST_QUERY = {
  page: { key: 'page', default: 1, parse: parsePageParam },
  query: { key: 'q', default: '' },
  roleFilter: { key: 'role', default: 'all' },
  view: { key: 'view', default: 'active' },
};

export function ManageUsers() {
  const {
    users: contextUsers,
    currentUser,
    saveUser,
    deleteUser,
    restoreUser,
    setUserStatus,
    useMockData,
    refreshUsers,
    bulkRecords,
  } = useAppData();
  const { addToast } = useToast();
  const { user: authUser } = useAuth();
  const showArchiveTabs = isSystemAdmin(authUser?.role);
  const [listParams, setListParams] = useListQueryParams(USER_LIST_QUERY);
  const { page, query, roleFilter, view } = listParams;
  const [searchDraft, setSearchDraft] = useState(query);
  const [suggestedUsers, setSuggestedUsers] = useState([]);
  const [suggestionLoading, setSuggestionLoading] = useState(false);
  const [suggestionError, setSuggestionError] = useState('');
  const [deleting, setDeleting] = useState(null);
  const [suspending, setSuspending] = useState(null);
  const [restoring, setRestoring] = useState(null);
  const [liveUsers, setLiveUsers] = useState([]);
  const [liveMeta, setLiveMeta] = useState(paginationMetaFromTotal(0, 1, TABLE_PAGE_SIZE));
  const [liveLoading, setLiveLoading] = useState(false);
  const [liveError, setLiveError] = useState(null);
  const [reloadToken, setReloadToken] = useState(0);
  const route = useModalRoute('/users', [...liveUsers, ...contextUsers], useMockData ? null : loadUserRoute);

  useEffect(() => { setSearchDraft(query); }, [query]);
  useEffect(() => {
    const term = searchDraft.trim();
    if (term.length < 2) return undefined;
    let cancelled = false;
    const timer = window.setTimeout(() => {
      if (useMockData) return;
      fetchUsersPage({ search: term, limit: 8, view }).then((result) => {
        if (!cancelled) setSuggestedUsers(result.users);
      }).catch(() => {
        if (!cancelled) {
          setSuggestedUsers([]);
          setSuggestionError('Search unavailable. Try again.');
        }
      }).finally(() => { if (!cancelled) setSuggestionLoading(false); });
    }, 300);
    return () => { cancelled = true; window.clearTimeout(timer); };
  }, [searchDraft, useMockData, view]);

  const suggestions = (useMockData
    ? contextUsers.filter((u) => `${u.name} ${u.email} ${u.department}`.toLowerCase().includes(searchDraft.trim().toLowerCase())).slice(0, 8)
    : suggestedUsers).filter(() => searchDraft.trim().length >= 2)
    .map((u) => ({ value: u.id, label: `${u.name} · ${u.email}`, user: u }));

  useEffect(() => {
    if (useMockData) return;
    let cancelled = false;
    setLiveLoading(true);
    setLiveError(null);
    const apiRole = roleFilter === 'all' ? undefined : uiDisplayRoleToApi(roleFilter);
    fetchUsersPage({
      page,
      limit: TABLE_PAGE_SIZE,
      search: query.trim() || undefined,
      role: apiRole,
      view: showArchiveTabs ? view : 'active',
    })
      .then((result) => {
        if (cancelled) return;
        setLiveUsers(result.users);
        setLiveMeta(result.meta);
      })
      .catch((err) => {
        if (cancelled) return;
        setLiveError(toUserFacingMessage(err) || 'Failed to load users');
      })
      .finally(() => {
        if (!cancelled) setLiveLoading(false);
      });
    return () => {
      cancelled = true;
    };
  }, [useMockData, page, query, roleFilter, view, reloadToken, showArchiveTabs]);

  const mockFiltered = useMemo(
    () =>
      contextUsers
        .filter((u) => (view === 'archived' ? u.status === 'archived' : u.status !== 'archived'))
        .filter((u) => roleFilter === 'all' || u.role === roleFilter)
        .filter((u) => `${u.name} ${u.email} ${u.department}`.toLowerCase().includes(query.toLowerCase())),
    [contextUsers, roleFilter, query, view],
  );

  const mockPage = useMemo(() => slicePage(mockFiltered, page, TABLE_PAGE_SIZE), [mockFiltered, page]);

  const list = useMockData ? mockPage.rows : liveUsers;
  const bulkSelection = usePageSelection(list.filter((row) => row.id !== currentUser.id), `${page}|${query}|${roleFilter}|${view}`);
  const listMeta = useMockData ? mockPage.meta : liveMeta;
  const listLoading = useMockData ? false : liveLoading;
  const listError = useMockData ? null : liveError;

  const roleCount = (r) => {
    if (useMockData) {
      return r === 'all' ? contextUsers.length : contextUsers.filter((u) => u.role === r).length;
    }
    if (r === roleFilter) return listMeta.total;
    return '—';
  };

  const reload = () => {
    if (useMockData) return;
    refreshUsers().catch(() => {});
    setReloadToken((t) => t + 1);
  };

  const openForm = (u) => {
    route.open(u ? 'edit' : 'create', u?.id);
  };

  const existingForForm = useMockData ? contextUsers : liveUsers;

  const isArchivedView = view === 'archived';

  return (
    <div>
      <RouteRecordStatus route={route} />
      <PageHeader
        title="Manage Users"
        description="Create and manage system accounts. System administrator access only."
        actions={
          !isArchivedView ? (
            <Button leftIcon={<PlusIcon className="h-4 w-4" />} onClick={() => openForm(null)}>
              Create user
            </Button>
          ) : null
        }
      />

      {showArchiveTabs && (
        <ListArchiveTabs
          value={view}
          onChange={(v) => setListParams({ view: v, page: 1 })}
        />
      )}

      <div className="mb-4 flex flex-wrap gap-1.5" role="group" aria-label="Filter by role">
        {['all', ...roles].map((r) => (
          <button key={r} type="button" aria-pressed={roleFilter === r} onClick={() => setListParams({ roleFilter: r, page: 1 })} className={`chip ${roleFilter === r ? 'border-neutral-active bg-neutral-active text-neutral-on-dark' : 'border-neutral-border bg-neutral-surface text-neutral-text-muted hover:bg-neutral-bg'}`}>
            {r === 'all' ? 'All roles' : r}
            <span className="font-mono opacity-70">{roleCount(r)}</span>
          </button>
        ))}
      </div>
      <div className="mb-3 flex max-w-xl flex-col gap-2 sm:flex-row sm:items-end">
        <SuggestionField
          className="min-w-0 flex-1"
          value={searchDraft}
          placeholder="Search name, email, department"
          label="Search users"
          onChange={(value) => {
            setSearchDraft(value);
            setSuggestedUsers([]);
            setSuggestionError('');
            setSuggestionLoading(!useMockData && value.trim().length >= 2);
          }}
          loading={suggestionLoading}
          error={suggestionError}
          options={suggestions}
          onSelect={(option) => { setSearchDraft(option.user.name); setListParams({ query: option.user.name, page: 1 }); }}
          onEnter={() => setListParams({ query: searchDraft, page: 1 })}
        />
        <Button variant="secondary" onClick={() => setListParams({ query: searchDraft, page: 1 })}>Search</Button>
        <ResetFiltersButton onClick={() => setListParams(listFilterResetPatch(USER_LIST_QUERY))} />
      </div>

      {listError && (
        <p className="mb-3 text-sm text-alert-critical-text">
          {listError}{' '}
          <button type="button" className="font-semibold underline" onClick={reload}>
            Retry
          </button>
        </p>
      )}

      <div className="panel overflow-x-auto">
        {showArchiveTabs && <div className="px-3 pt-3"><BulkRecordActions selection={bulkSelection} entity="users" archived={isArchivedView} onApply={bulkRecords} onComplete={reload} /></div>}
        <table className="w-full min-w-[860px]">
          <caption className="sr-only">User accounts</caption>
          <thead className="border-b border-neutral-border bg-neutral-bg">
            <tr>
              {showArchiveTabs && <th scope="col" className="table-head">Select</th>}
              {['User', 'Role', 'Department', 'Account Status', 'Last Activity', ''].map((h) => (
                <th key={h} scope="col" className="table-head">{h}</th>
              ))}
            </tr>
          </thead>
          <tbody className="divide-y divide-neutral-border">
              {(listLoading) && <TableSkeleton columns={5 + (showArchiveTabs ? 1 : 0)} />}
            {!(listLoading) && list.map((u) => {
              const isSelf = u.id === currentUser.id;
              return (
                <tr key={u.id} className="hover:bg-neutral-bg">
                  {showArchiveTabs && <td className="table-cell"><Checkbox label={<span className="sr-only">Select {u.name}</span>} checked={bulkSelection.selectedIds.includes(u.id)} disabled={isSelf} onChange={() => bulkSelection.toggle(u.id)} /></td>}
                  <td className="table-cell">
                    <div className="flex items-center gap-3">
                      <Avatar name={u.name} alt={u.name} src={u.avatar} size="sm" />
                      <div>
                        <p className="font-semibold text-neutral-text">{u.name} {isSelf && <span className="ml-1 font-mono text-[10px] text-neutral-text-muted">(YOU)</span>}</p>
                        <p className="text-xs text-neutral-text-muted">{u.email}</p>
                      </div>
                    </div>
                  </td>
                  <td className="table-cell"><span className="rounded border border-neutral-border bg-neutral-surface px-2 py-0.5 text-xs font-medium text-neutral-text">{u.role}</span></td>
                  <td className="table-cell text-sm text-neutral-text-muted">{u.department}</td>
                  <td className="table-cell"><StatusPill meta={accountStatusMeta[u.status]} /></td>
                  <td className="table-cell font-mono text-xs text-neutral-text-muted">{timeAgo(u.lastActivity)}</td>
                  <td className="table-cell">
                    <div className="flex justify-end gap-1">
                      {isArchivedView ? (
                        <Button
                          size="small"
                          variant="tertiary"
                          iconOnly={<RotateCcwIcon className="h-4 w-4" />}
                          aria-label={`Restore ${u.name}`}
                          onClick={() => setRestoring(u)}
                        />
                      ) : (
                        <>
                          <Button size="small" variant="tertiary" iconOnly={<PencilIcon className="h-4 w-4" />} aria-label={`Edit ${u.name}`} onClick={() => openForm(u)} />
                          {u.status === 'suspended' || u.status === 'pending' ? (
                            <Button size="small" variant="tertiary" iconOnly={<CircleCheckIcon className="h-4 w-4" />} aria-label={`Activate ${u.name}`} onClick={async () => { try { await setUserStatus(u.id, 'active'); addToast({ type: 'success', message: `${u.name} activated` }); reload(); } catch { /* context */ } }} />
                          ) : (
                            <Button size="small" variant="tertiary" iconOnly={<BanIcon className="h-4 w-4" />} aria-label={`Suspend ${u.name}`} disabled={isSelf} onClick={() => setSuspending(u)} />
                          )}
                          <Button size="small" variant="tertiary" iconOnly={<TrashIcon className="h-4 w-4" />} aria-label={`Archive ${u.name}`} disabled={isSelf} onClick={() => setDeleting(u)} />
                        </>
                      )}
                    </div>
                  </td>
                </tr>
              );
            })}
          </tbody>
        </table>
        {!list.length && !listLoading && <p className="py-12 text-center text-sm text-neutral-text-muted">No users match these filters.</p>}
        <TablePagination
          page={listMeta.page}
          totalPages={listMeta.totalPages}
          total={listMeta.total}
          limit={listMeta.limit ?? TABLE_PAGE_SIZE}
          rowLabel="users"
          loading={listLoading}
          onPrevious={() => setListParams({ page: Math.max(1, page - 1) })}
          onNext={() => setListParams({ page: page + 1 })}
        />
      </div>

      <UserFormDialog
        isOpen={route.action === 'create' || (route.action === 'edit' && Boolean(route.record))}
        onClose={route.close}
        user={route.action === 'edit' ? route.record : null}
        existing={existingForForm}
        onSave={async (u) => {
          await saveUser(u, route.action === 'edit');
          reload();
        }}
      />
      <ConfirmDialog
        isOpen={Boolean(deleting)}
        onClose={() => setDeleting(null)}
        onConfirm={async () => {
          if (deleting) {
            try {
              await deleteUser(deleting.id);
              addToast({ type: 'success', message: `${deleting.name} archived` });
              reload();
            } catch {
              /* context toast */
            }
            setDeleting(null);
          }
        }}
        title={`Archive ${deleting?.name ?? 'user'}?`}
        description="The account will be archived and hidden from active lists. The user cannot sign in until restored. Past activity remains in the audit log."
        confirmLabel="Archive user"
        destructive
        acknowledgement="I understand this can be restored from the Archived tab."
      />
      <ConfirmDialog
        isOpen={Boolean(suspending)}
        onClose={() => setSuspending(null)}
        onConfirm={async () => {
          if (suspending) {
            try {
              await setUserStatus(suspending.id, 'suspended');
              addToast({ type: 'info', message: `${suspending.name} suspended` });
              reload();
            } catch {
              /* context toast */
            }
            setSuspending(null);
          }
        }}
        title={`Suspend ${suspending?.name ?? 'user'}?`}
        description="The user will be signed out and blocked from ERRS until reactivated."
        confirmLabel="Suspend user"
        destructive
      />
      <ConfirmDialog
        isOpen={Boolean(restoring)}
        onClose={() => setRestoring(null)}
        onConfirm={async () => {
          if (!restoring) return;
          try {
            await restoreUser(restoring.id);
            addToast({ type: 'success', message: `${restoring.name} restored` });
            reload();
          } catch {
            /* context toast */
          }
          setRestoring(null);
        }}
        title={`Restore ${restoring?.name ?? 'user'}?`}
        description="The account returns to the active list. If it was suspended before archive, review status after restore."
        confirmLabel="Restore user"
      />
    </div>
  );
}
