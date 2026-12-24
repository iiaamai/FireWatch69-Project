import { TableSkeleton } from '../components/ReadSkeleton.jsx';
import { useEffect, useMemo, useState } from 'react';
import { useNavigate } from 'react-router-dom';
import { PlusIcon, PencilIcon, NavigationIcon, EyeIcon, TrashIcon, RotateCcwIcon } from 'lucide-react';
import { PageHeader } from '../components/PageHeader.jsx';
import { Button } from '../components/Button.jsx';
import { AvatarGroup } from '../components/Avatar.jsx';
import { StatusPill } from '../components/StatusPill.jsx';
import { TeamFormDialog } from '../components/teams/TeamFormDialog.jsx';
import { TeamDetailsDrawer } from '../components/responders/TeamDetailsDrawer.jsx';
import { ConfirmDialog } from '../components/ConfirmDialog.jsx';
import { TablePagination } from '../components/TablePagination.jsx';
import { useAppData } from '../contexts/AppDataContext.jsx';
import { useToast } from '../components/ToastProvider.jsx';
import { teamStatusMeta } from '../utils/status.js';
import { TABLE_PAGE_SIZE } from '../constants/pagination.js';
import { slicePage } from '../utils/clientPagination.js';
import { fetchTeamsPage } from '../services/teamService.js';
import { useListQueryParams, parsePageParam } from '../hooks/useListQueryParams.js';
import { DeferredSearchField } from '../components/DeferredSearchField.jsx';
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

const loadTeamRoute = (id) => findRouteRecord(id, fetchTeamsPage, 'teams');

const TEAM_LIST_QUERY = {
  page: { key: 'page', default: 1, parse: parsePageParam },
  query: { key: 'q', default: '' },
  view: { key: 'view', default: 'active' },
};

export function TeamManagement() {
  const navigate = useNavigate();
  const { addToast } = useToast();
  const { teams: contextTeams, incidents, saveTeam, setTeamStatus, deleteTeam, restoreTeam, bulkRecords, useMockData } = useAppData();
  const { user: authUser } = useAuth();
  const showArchiveTabs = isSystemAdmin(authUser?.role);
  const [listParams, setListParams] = useListQueryParams(TEAM_LIST_QUERY);
  const { page, query, view } = listParams;
  const [liveTeams, setLiveTeams] = useState([]);
  const [liveMeta, setLiveMeta] = useState({ page: 1, limit: TABLE_PAGE_SIZE, total: 0, totalPages: 1 });
  const [liveLoading, setLiveLoading] = useState(false);
  const [liveError, setLiveError] = useState(null);
  const [reloadToken, setReloadToken] = useState(0);
  const route = useModalRoute('/teams', [...liveTeams, ...contextTeams], useMockData ? null : loadTeamRoute);
  const [deleteTeamId, setDeleteTeamId] = useState(null);
  const [restoreTeamTarget, setRestoreTeamTarget] = useState(null);

  const teams = useMockData ? contextTeams : contextTeams;
  const counts = Object.keys(teamStatusMeta).map((s) => ({ s, n: teams.filter((t) => t.status === s).length }));
  const viewing = route.action === 'details' ? route.record : null;
  const editing = route.action === 'edit' ? route.record : null;

  useEffect(() => {
    if (useMockData) return;
    let cancelled = false;
    setLiveLoading(true);
    setLiveError(null);
    fetchTeamsPage({
      page,
      limit: TABLE_PAGE_SIZE,
      search: query.trim() || undefined,
      view: showArchiveTabs ? view : 'active',
    })
      .then((result) => {
        if (cancelled) return;
        setLiveTeams(result.teams);
        setLiveMeta(result.meta);
      })
      .catch((err) => {
        if (cancelled) return;
        setLiveError(toUserFacingMessage(err) || 'Failed to load teams');
      })
      .finally(() => {
        if (!cancelled) setLiveLoading(false);
      });
    return () => {
      cancelled = true;
    };
  }, [useMockData, page, query, view, reloadToken, showArchiveTabs]);

  const isTeamArchived = (t) => t.archived || t.recordStatus === 'archived';

  const mockFiltered = useMemo(
    () =>
      contextTeams
        .filter((t) => (view === 'archived' ? isTeamArchived(t) : !isTeamArchived(t)))
        .filter((t) => `${t.name} ${t.department} ${t.leader} ${t.callsign}`.toLowerCase().includes(query.toLowerCase())),
    [contextTeams, query, view],
  );
  const mockPage = useMemo(() => slicePage(mockFiltered, page, TABLE_PAGE_SIZE), [mockFiltered, page]);

  const list = useMockData ? mockPage.rows : liveTeams;
  const bulkSelection = usePageSelection(list, `${page}|${query}|${view}`);
  const listMeta = useMockData ? mockPage.meta : liveMeta;
  const listLoading = useMockData ? false : liveLoading;

  const bumpReload = () => setReloadToken((t) => t + 1);

  const openEdit = (t) => {
    route.open(t ? 'edit' : 'create', t?.id);
  };

  const isArchivedView = view === 'archived';

  return (
    <div>
      <RouteRecordStatus route={route} />
      <PageHeader
        title="Team Management"
        description="Maintain fire response teams, their members, leaders, and availability."
        actions={
          !isArchivedView ? (
            <Button leftIcon={<PlusIcon className="h-4 w-4" />} onClick={() => openEdit(null)}>
              Create team
            </Button>
          ) : null
        }
      />

      {showArchiveTabs && (
        <ListArchiveTabs value={view} onChange={(v) => setListParams({ view: v, page: 1 })} />
      )}

      <div className="mb-4 grid grid-cols-2 gap-3 sm:grid-cols-5">
        {counts.map(({ s, n }) => (
          <div key={s} className="panel flex items-center justify-between p-3">
            <StatusPill meta={teamStatusMeta[s]} />
            <span className="text-2xl font-bold tabular-nums text-neutral-text">{n}</span>
          </div>
        ))}
      </div>

      <div className="mb-3 flex max-w-xl flex-col gap-2 sm:flex-row sm:items-end">
        <DeferredSearchField
          className="min-w-0 flex-1"
          value={query}
          placeholder="Search teams, leaders, departments"
          aria-label="Search teams"
          onSearch={(q) => setListParams({ query: q, page: 1 })}
        />
        <ResetFiltersButton onClick={() => setListParams(listFilterResetPatch(TEAM_LIST_QUERY))} />
      </div>

      {liveError && !useMockData && (
        <p className="mb-3 text-sm text-alert-critical-text">
          {liveError}{' '}
          <button type="button" className="font-semibold underline" onClick={bumpReload}>
            Retry
          </button>
        </p>
      )}

      <div className="panel overflow-x-auto">
        {showArchiveTabs && <div className="px-3 pt-3"><BulkRecordActions selection={bulkSelection} entity="teams" archived={isArchivedView} onApply={bulkRecords} onComplete={bumpReload} /></div>}
        <table className="w-full min-w-[900px]">
          <caption className="sr-only">Response teams</caption>
          <thead className="border-b border-neutral-border bg-neutral-bg">
            <tr>
              {showArchiveTabs && <th scope="col" className="table-head">Select</th>}
              <th scope="col" className="table-head">Team</th>
              <th scope="col" className="table-head">Department</th>
              <th scope="col" className="table-head">Team Leader</th>
              <th scope="col" className="table-head">Members</th>
              <th scope="col" className="table-head">Current Assignment</th>
              <th scope="col" className="table-head">Availability</th>
              <th scope="col" className="table-head text-right">Actions</th>
            </tr>
          </thead>
          <tbody className="divide-y divide-neutral-border">
              {(listLoading) && <TableSkeleton columns={7 + (showArchiveTabs ? 1 : 0)} />}
            {!(listLoading) && list.map((t) => {
              const inc = incidents.find((i) => i.id === t.assignedIncidentId);
              return (
                <tr key={t.id} className="hover:bg-neutral-bg">
                  {showArchiveTabs && <td className="table-cell"><Checkbox label={<span className="sr-only">Select {t.name}</span>} checked={bulkSelection.selectedIds.includes(t.id)} onChange={() => bulkSelection.toggle(t.id)} /></td>}
                  <td className="table-cell">
                    <p className="font-semibold text-neutral-text">{t.name}</p>
                    <p className="font-mono text-[11px] text-neutral-text-muted">{t.callsign}</p>
                  </td>
                  <td className="table-cell max-w-[220px] text-sm text-neutral-text-muted"><span className="line-clamp-2">{t.department}</span></td>
                  <td className="table-cell">{t.leader}</td>
                  <td className="table-cell">
                    <div className="flex items-center gap-2">
                      <AvatarGroup size="xs" max={3} avatars={t.members.map((m) => ({ name: m.name, alt: m.name }))} />
                      <span className="font-mono text-xs text-neutral-text-muted">{t.members.length}</span>
                    </div>
                  </td>
                  <td className="table-cell text-sm">
                    {inc ? (
                      <button type="button" onClick={() => navigate(`/incidents?id=${inc.id}`)} className="text-left hover:underline">
                        <span className="font-mono text-xs font-semibold">{inc.incidentCode}</span>
                        <span className="block text-xs text-neutral-text-muted">{inc.location}</span>
                      </button>
                    ) : (
                      <span className="text-neutral-text-muted">—</span>
                    )}
                  </td>
                  <td className="table-cell"><StatusPill meta={teamStatusMeta[t.status]} /></td>
                  <td className="table-cell">
                    <div className="flex justify-end gap-1">
                      <Button size="small" variant="tertiary" iconOnly={<EyeIcon className="h-4 w-4" />} aria-label={`View ${t.name}`} onClick={() => route.open('details', t.id)} />
                      <Button size="small" variant="tertiary" iconOnly={<PencilIcon className="h-4 w-4" />} aria-label={`Edit ${t.name}`} onClick={() => openEdit(t)} />
                      <Button size="small" variant="tertiary" iconOnly={<NavigationIcon className="h-4 w-4" />} aria-label={`Track ${t.name}`} onClick={() => navigate(`/responders?team=${t.id}`)} />
                      {isArchivedView && showArchiveTabs ? (
                        <Button
                          size="small"
                          variant="tertiary"
                          iconOnly={<RotateCcwIcon className="h-4 w-4" />}
                          aria-label={`Restore ${t.name}`}
                          onClick={() => setRestoreTeamTarget(t)}
                        />
                      ) : null}
                    </div>
                  </td>
                </tr>
              );
            })}
          </tbody>
        </table>
        {!list.length && !listLoading && <p className="py-12 text-center text-sm text-neutral-text-muted">No teams match this search.</p>}
        <TablePagination
          page={listMeta.page}
          totalPages={listMeta.totalPages}
          total={listMeta.total}
          limit={listMeta.limit ?? TABLE_PAGE_SIZE}
          rowLabel="teams"
          loading={listLoading}
          onPrevious={() => setListParams({ page: Math.max(1, page - 1) })}
          onNext={() => setListParams({ page: page + 1 })}
        />
      </div>

      <TeamFormDialog
        isOpen={route.action === 'create' || Boolean(editing)}
        onClose={route.close}
        team={editing}
        existingTeams={teams}
        useMockData={useMockData}
        canEditResponders={isSystemAdmin(authUser?.role)}
        onSave={async (t) => {
          await saveTeam(t, Boolean(editing));
          addToast({ type: 'success', message: editing ? `${t.name} updated` : `${t.name} created` });
          bumpReload();
        }}
      />

      <TeamDetailsDrawer
        team={viewing}
        onClose={route.close}
        footer={
          viewing && (
            <div className="space-y-3">
              <div>
                <p className="eyebrow mb-1.5">Update availability</p>
                <div className="flex gap-2" role="group" aria-label="Availability">
                  {['available', 'unavailable'].map((s) => (
                    <button
                      key={s}
                      type="button"
                      aria-pressed={viewing.status === s}
                      disabled={Boolean(viewing.assignedIncidentId) && s === 'unavailable'}
                      onClick={() => setTeamStatus(viewing.id, s)}
                      className={`chip flex-1 justify-center py-2 disabled:cursor-not-allowed disabled:opacity-40 ${viewing.status === s ? 'border-neutral-active bg-neutral-active text-neutral-on-dark' : 'border-neutral-border bg-neutral-surface text-neutral-text-muted hover:bg-neutral-bg'}`}
                    >
                      {teamStatusMeta[s].label}
                    </button>
                  ))}
                </div>
                {viewing.assignedIncidentId && <p className="mt-1 text-xs text-neutral-text-muted">Team is on an active assignment and can’t be set unavailable.</p>}
              </div>
              <div className="flex gap-2">
                <Button variant="secondary" className="flex-1" leftIcon={<PencilIcon className="h-4 w-4" />} onClick={() => openEdit(viewing)}>Edit team</Button>
                <Button className="flex-1" leftIcon={<NavigationIcon className="h-4 w-4" />} onClick={() => navigate(`/responders?team=${viewing.id}`)}>Track responders</Button>
              </div>
              {!viewing.assignedIncidentId && !isArchivedView && (
                <Button variant="secondary" className="w-full text-alert-critical-text" leftIcon={<TrashIcon className="h-4 w-4" />} onClick={() => setDeleteTeamId(viewing.id)}>
                  Archive team
                </Button>
              )}
            </div>
          )
        }
      />

      <ConfirmDialog
        isOpen={Boolean(deleteTeamId)}
        onClose={() => setDeleteTeamId(null)}
        onConfirm={async () => {
          if (!deleteTeamId) return;
          await deleteTeam(deleteTeamId);
          setDeleteTeamId(null);
          route.close();
          bumpReload();
        }}
        title="Archive team?"
        description="The team will be archived and hidden from active rosters. Teams with active assignments cannot be archived."
        confirmLabel="Archive team"
        destructive
      />
      <ConfirmDialog
        isOpen={Boolean(restoreTeamTarget)}
        onClose={() => setRestoreTeamTarget(null)}
        onConfirm={async () => {
          if (!restoreTeamTarget) return;
          await restoreTeam(restoreTeamTarget.id);
          setRestoreTeamTarget(null);
          bumpReload();
        }}
        title={`Restore ${restoreTeamTarget?.name ?? 'team'}?`}
        description="The team returns to the active roster. Assignments are not recreated."
        confirmLabel="Restore team"
      />
    </div>
  );
}
