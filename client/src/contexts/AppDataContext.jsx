/* eslint-disable react-refresh/only-export-components */
import { createContext, useCallback, useContext, useEffect, useMemo, useRef, useState } from 'react';
import { useToast } from '../components/ToastProvider.jsx';
import { createInitialMockStore, ROLE_LABELS } from '../data/buildMockStore.js';
import { buildRoute, distance, routeLength } from '../utils/geo.js';
import { nowIso } from '../utils/time.js';
import { incidentStatusMeta } from '../utils/status.js';
import { getClientEnv } from '../config/env.js';
import { useAuth } from '../contexts/AuthContext.jsx';
import { toUserFacingMessage } from '../utils/userFacingError.js';
import { connectIncidentUpdates } from '../services/realtimeService.js';
import {
  fetchIncidentsPage,
  fetchHistoryIncidentsPage,
  loadIncidentWithTimeline,
  patchIncidentStatus,
  createStaffEncodedIncidentApi,
  archiveIncidentApi,
  restoreIncidentApi,
} from '../services/incidentService.js';
import {
  assignTeamToIncidentApi,
  createTeamApi,
  deleteTeamApi,
  fetchTeamsPage,
  restoreTeamApi,
  updateTeamApi,
} from '../services/teamService.js';
import {
  createUserApi,
  deleteUserApi,
  fetchUsersPage,
  patchUserStatusApi,
  restoreUserApi,
  updateUserApi,
} from '../services/userService.js';
import {
  fetchEvacuationCentersPage,
  patchEvacuationCenterApi,
  createEvacuationCenterApi,
  updateEvacuationCenterApi,
  deleteEvacuationCenterApi,
  restoreEvacuationCenterApi,
} from '../services/evacuationService.js';
import {
  fetchNotificationsPage,
  markAllNotificationsReadApi,
  markNotificationReadApi,
  postNotificationApi,
} from '../services/notificationService.js';
import { postActivityLogApi } from '../services/activityLogService.js';
import { bulkRecordsApi } from '../services/bulkRecordService.js';
import { mapUiUserToCreatePayload, mapUiUserToUpdatePayload } from '../utils/userApiMap.js';
import { uiCenterStatusToAvailability } from '../utils/evacuationApiMap.js';
import { mapUiStatusToApi } from '../utils/incidentApiMap.js';
import {
  enrichTeamsWithIncidentPositions,
  mapUiStatusToAvailability,
  mapUiTeamToApiPayload,
} from '../utils/teamApiMap.js';

const AppDataContext = createContext(null);

const LIVE_STUB_USER = {
  id: '',
  name: 'Official',
  email: '',
  phone: '',
  status: 'active',
  department: '',
  role: 'Barangay official',
  roleKey: 'barangay_official',
  lastActivity: null,
};

function createEmptyLiveSeed() {
  return {
    incidents: [],
    teams: [],
    centers: [],
    users: [],
    logs: [],
    notifications: [],
    history: [],
    currentUser: null,
  };
}

function authUserToUi(user) {
  return {
    id: user.id,
    name: user.fullName,
    email: user.email,
    phone: user.phoneNumber ?? '',
    status: user.accountStatus,
    department: user.departmentOrTeam ?? '',
    role: ROLE_LABELS[user.role] ?? user.role,
    roleKey: user.role,
    lastActivity: user.updatedAt,
  };
}

export function AppDataProvider({ children }) {
  const { addToast } = useToast();
  const { user: authUser } = useAuth();
  const useMockData = getClientEnv().useMock;
  const mockStore = useMemo(() => (useMockData ? createInitialMockStore() : null), [useMockData]);
  const liveSeed = useMemo(() => createEmptyLiveSeed(), []);
  const seed = mockStore ?? liveSeed;

  const [incidents, setIncidents] = useState(() => seed.incidents);
  const [teams, setTeams] = useState(() => seed.teams);
  const [centers, setCenters] = useState(() => seed.centers);
  const [users, setUsers] = useState(() => seed.users);
  const [logs, setLogs] = useState(() => seed.logs);
  const [notifications, setNotifications] = useState(() => seed.notifications);
  const [history, setHistory] = useState(() => seed.history);
  const [incidentsLoading, setIncidentsLoading] = useState(false);
  const [incidentsError, setIncidentsError] = useState(null);
  const [incidentsVersion, setIncidentsVersion] = useState(0);
  const [realtimeConnected, setRealtimeConnected] = useState(false);
  const [incidentsMeta, setIncidentsMeta] = useState({
    page: 1,
    limit: 25,
    total: 0,
    totalPages: 0,
  });
  const [usersLoading, setUsersLoading] = useState(false);
  const [usersError, setUsersError] = useState(null);
  const counter = useRef(200);
  const lastIncidentQuery = useRef({ page: 1, limit: 100 });

  const sessionUserId = mockStore?.currentUser?.id;
  const mockCurrentUser =
    useMockData && sessionUserId
      ? users.find((u) => u.id === sessionUserId) ?? mockStore?.currentUser ?? users[0]
      : null;
  const currentUser = useMockData
    ? mockCurrentUser ?? LIVE_STUB_USER
    : authUser
      ? authUserToUi(authUser)
      : LIVE_STUB_USER;

  const nextId = (prefix) => `${prefix}-${++counter.current}`;

  const addLog = useCallback(
    (action, module, description, incidentId = null, entityId = null) => {
      if (useMockData) {
        setLogs((prev) => [
          {
            id: nextId('L'),
            userName: currentUser?.name ?? 'Unknown',
            action,
            module,
            timestamp: nowIso(),
            incidentId,
            description,
          },
          ...prev,
        ]);
        return;
      }
      if (authUser?.role !== 'system_admin') return;
      postActivityLogApi({
        action,
        module,
        description,
        incidentId: incidentId ?? undefined,
        entityId: entityId ?? undefined,
      }).catch(() => {});
    },
    [currentUser?.name, useMockData, authUser?.role],
  );

  const pushNotification = useCallback(
    (n) => {
      if (useMockData) {
        setNotifications((prev) => [{ ...n, id: nextId('N'), timestamp: nowIso(), read: false }, ...prev]);
        return;
      }
      postNotificationApi(n)
        .then((created) => {
          setNotifications((prev) => [created, ...prev]);
        })
        .catch(() => {});
    },
    [useMockData],
  );

  const refreshIncidents = useCallback(
    async (query = {}) => {
      if (useMockData) return;
      setIncidentsLoading(true);
      setIncidentsError(null);
      try {
        const q = { ...lastIncidentQuery.current, ...query };
        lastIncidentQuery.current = q;
        const result = await fetchIncidentsPage(q);
        setIncidents(result.incidents);
        setIncidentsMeta(result.meta);
      } catch (err) {
        setIncidentsError(toUserFacingMessage(err) || 'Failed to load incidents');
      } finally {
        setIncidentsLoading(false);
      }
    },
    [useMockData],
  );

  const hydrateIncident = useCallback(async (id) => {
    const ui = await loadIncidentWithTimeline(id);
    setIncidents((prev) => {
      if (prev.some((i) => i.id === id)) {
        return prev.map((i) => (i.id === id ? ui : i));
      }
      return [ui, ...prev];
    });
    return ui;
  }, []);

  const refreshTeams = useCallback(async () => {
    if (useMockData) return;
    const result = await fetchTeamsPage({ page: 1, limit: 100 });
    setTeams(result.teams);
  }, [useMockData]);

  const refreshUsers = useCallback(async () => {
    if (useMockData) return;
    if (authUser?.role !== 'system_admin') return;
    setUsersLoading(true);
    setUsersError(null);
    try {
      const result = await fetchUsersPage({ page: 1, limit: 100 });
      setUsers(result.users);
    } catch (err) {
      setUsersError(toUserFacingMessage(err) || 'Failed to load users');
    } finally {
      setUsersLoading(false);
    }
  }, [useMockData, authUser?.role]);

  const refreshCenters = useCallback(async () => {
    if (useMockData) return;
    const result = await fetchEvacuationCentersPage({ page: 1, limit: 100 });
    setCenters(result.centers);
  }, [useMockData]);

  const refreshHistory = useCallback(async () => {
    if (useMockData) return;
    const result = await fetchHistoryIncidentsPage({ page: 1, limit: 100 });
    setHistory(result.history);
  }, [useMockData]);

  const refreshNotifications = useCallback(async () => {
    if (useMockData) return;
    const result = await fetchNotificationsPage({ page: 1, limit: 100, filter: 'all' });
    setNotifications(result.notifications);
  }, [useMockData]);

  useEffect(() => {
    if (useMockData || !authUser) return;
    refreshIncidents({ page: 1, limit: 100 });
    refreshTeams().catch(() => {});
    refreshUsers().catch(() => {});
    refreshCenters().catch(() => {});
    refreshHistory().catch(() => {});
    refreshNotifications().catch(() => {});
  }, [
    useMockData,
    authUser,
    refreshIncidents,
    refreshTeams,
    refreshUsers,
    refreshCenters,
    refreshHistory,
    refreshNotifications,
  ]);

  useEffect(() => {
    if (useMockData || !authUser) return undefined;
    let refreshTimer;
    const onIncidentEvent = (event) => {
      setIncidentsVersion((version) => version + 1);
      if (event.reportSource === 'resident_app' || event.reportSource === 'guest_app') {
        addToast({ type: 'info', message: `New SOS #${event.incidentCode}` });
      }
      window.clearTimeout(refreshTimer);
      refreshTimer = window.setTimeout(() => {
        refreshIncidents();
        refreshNotifications().catch(() => {});
      }, 500);
    };
    const disconnect = connectIncidentUpdates({
      onCreated: onIncidentEvent,
      onUpdated: () => {
        setIncidentsVersion((version) => version + 1);
        window.clearTimeout(refreshTimer);
        refreshTimer = window.setTimeout(() => {
          refreshIncidents();
          refreshNotifications().catch(() => {});
        }, 500);
      },
      onConnectionChange: setRealtimeConnected,
    });
    return () => {
      disconnect();
      window.clearTimeout(refreshTimer);
      setRealtimeConnected(false);
    };
  }, [useMockData, authUser, addToast, refreshIncidents, refreshNotifications]);

  useEffect(() => {
    if (useMockData || !authUser || realtimeConnected) return undefined;
    const poll = window.setInterval(() => refreshIncidents(), 30_000);
    return () => window.clearInterval(poll);
  }, [useMockData, authUser, realtimeConnected, refreshIncidents]);

  useEffect(() => {
    if (useMockData || !authUser) return undefined;
    const onPush = () => { void refreshNotifications().catch(() => {}); };
    window.addEventListener('firewatch:push', onPush);
    return () => window.removeEventListener('firewatch:push', onPush);
  }, [useMockData, authUser, refreshNotifications]);

  const teamsForUi = useMemo(
    () => (useMockData ? teams : enrichTeamsWithIncidentPositions(teams, incidents)),
    [teams, incidents, useMockData],
  );

  const appendTimeline = (inc, label, actor) => ({
    ...inc,
    lastUpdate: nowIso(),
    timeline: [...inc.timeline, { id: nextId('t'), time: nowIso(), label, actor }],
  });

  const setIncidentStatus = async (id, status, note) => {
    const inc = incidents.find((i) => i.id === id);
    if (!inc) return;

    if (!useMockData) {
      try {
        await patchIncidentStatus(id, {
          status: mapUiStatusToApi(status),
          note,
        });
        await hydrateIncident(id);
        const type =
          status === 'resolved'
            ? 'resolved'
            : status === 'contained'
              ? 'contained'
              : status === 'verified'
                ? 'verified'
                : 'status_changed';
        pushNotification({
          type,
          title: `Fire incident ${incidentStatusMeta[status].label.toLowerCase()}`,
          message: `${inc.incidentCode} · ${inc.location}`,
          severity: inc.severity,
          incidentId: id,
        });
        addLog(
          status === 'resolved' ? 'Resolved incident' : 'Changed status',
          'Incidents',
          `${inc.incidentCode} marked as ${incidentStatusMeta[status].label}.`,
          id,
        );
        addToast({
          type: 'success',
          message: `${inc.incidentCode} marked as ${incidentStatusMeta[status].label}`,
        });
      } catch (err) {
        addToast({ type: 'error', message: toUserFacingMessage(err) || 'Status update failed' });
      }
      return;
    }

    const label = `Status updated to ${incidentStatusMeta[status].label}${note ? ` — ${note}` : ''}`;
    setIncidents((prev) => prev.map((i) => (i.id === id ? appendTimeline({ ...i, status }, label, currentUser.name) : i)));
    if (status === 'resolved') {
      setTeams((prev) =>
        prev.map((t) =>
          t.assignedIncidentId === id ? { ...t, status: 'available', assignedIncidentId: null, route: [], etaMin: null } : t,
        ),
      );
    }
    const type = status === 'resolved' ? 'resolved' : status === 'contained' ? 'contained' : status === 'verified' ? 'verified' : 'status_changed';
    pushNotification({
      type,
      title: `Fire incident ${incidentStatusMeta[status].label.toLowerCase()}`,
      message: `${inc.incidentCode} · ${inc.location}`,
      severity: inc.severity,
      incidentId: id,
    });
    addLog(status === 'resolved' ? 'Resolved incident' : 'Changed status', 'Incidents', `${inc.incidentCode} marked as ${incidentStatusMeta[status].label}.`, id);
    addToast({ type: 'success', message: `${inc.incidentCode} marked as ${incidentStatusMeta[status].label}` });
  };

  const assignTeam = async (incidentId, teamIds) => {
    const requestedTeamIds = (Array.isArray(teamIds) ? teamIds : [teamIds]).filter(Boolean);
    if (!requestedTeamIds.length) return;
    if (!useMockData) {
      const inc = incidents.find((i) => i.id === incidentId);
      const selectedTeams = teamsForUi.filter((t) => requestedTeamIds.includes(t.id));
      if (!inc || !selectedTeams.length) return;
      try {
        const result = await assignTeamToIncidentApi(incidentId, requestedTeamIds);
        await refreshTeams();
        setIncidents((prev) =>
          prev.map((i) =>
            i.id === incidentId
              ? {
                  ...result.incident,
                  assignedTeamIds: result.incident.assignedTeamIds,
                  assignedTeamId: result.incident.assignedTeamId ?? result.incident.assignedTeamIds?.[0] ?? null,
                  status: result.incident.status === 'reported' ? 'dispatched' : result.incident.status,
                }
              : i,
          ),
        );
        await hydrateIncident(incidentId);
        pushNotification({
          type: 'dispatched',
          title: 'Response team dispatched',
          message: `${selectedTeams.map((team) => team.name).join(', ')} → ${inc.location}`,
          severity: inc.severity,
          incidentId,
        });
        addLog(
          inc.assignedTeamIds?.length ? 'Assigned reinforcement teams' : 'Dispatched response teams',
          'Incidents',
          `${selectedTeams.map((team) => team.name).join(', ')} assigned to ${inc.incidentCode}.`,
          incidentId,
        );
        addToast({ type: 'success', message: `${selectedTeams.map((team) => team.name).join(', ')} assigned to ${inc.incidentCode}` });
      } catch (err) {
        addToast({ type: 'error', message: toUserFacingMessage(err) || 'Dispatch failed' });
      }
      return;
    }
    const inc = incidents.find((i) => i.id === incidentId);
    const selectedTeams = teams.filter((t) => requestedTeamIds.includes(t.id));
    if (!inc || !selectedTeams.length) return;
    setTeams((prev) =>
      prev.map((t) => {
        if (requestedTeamIds.includes(t.id)) {
          const route = buildRoute(t.position, inc.position);
          return {
            ...t,
            status: 'dispatched',
            assignedIncidentId: incidentId,
            route,
            etaMin: Math.max(1, Math.ceil(routeLength(route, t.position) / 100)),
          };
        }
        return t;
      }),
    );
    const stageIndex = ['reported', 'verified'].includes(inc.status);
    setIncidents((prev) =>
      prev.map((i) =>
        i.id === incidentId
          ? appendTimeline(
              { ...i, assignedTeamId: i.assignedTeamId ?? requestedTeamIds[0], assignedTeamIds: [...new Set([...(i.assignedTeamIds ?? (i.assignedTeamId ? [i.assignedTeamId] : [])), ...requestedTeamIds])], dispatchFailed: false, status: stageIndex ? 'dispatched' : i.status },
              `${selectedTeams.map((team) => team.name).join(', ')} ${inc.assignedTeamIds?.length ? 'assigned as reinforcement' : 'dispatched'}`,
              currentUser.name,
            )
          : i,
      ),
    );
    pushNotification({ type: 'dispatched', title: inc.assignedTeamIds?.length ? 'Reinforcement teams assigned' : 'Response teams dispatched', message: `${selectedTeams.map((team) => team.name).join(', ')} → ${inc.location}`, severity: inc.severity, incidentId });
    addLog(inc.assignedTeamIds?.length ? 'Assigned reinforcement teams' : 'Dispatched response teams', 'Incidents', `${selectedTeams.map((team) => team.name).join(', ')} assigned to ${inc.incidentCode}.`, incidentId);
    addToast({ type: 'info', message: `${selectedTeams.length} team${selectedTeams.length === 1 ? '' : 's'} assigned to ${inc.incidentCode}` });
  };

  const retryDispatch = async (incidentId) => {
    const inc = incidents.find((i) => i.id === incidentId);
    if (!inc) return;
    const available = teamsForUi
      .filter((t) => t.status === 'available')
      .sort((a, b) => distance(a.position, inc.position) - distance(b.position, inc.position));
    if (!available.length) {
      addToast({ type: 'error', message: 'No available teams. Request mutual aid from BFP Manila District.' });
      return;
    }
    await assignTeam(incidentId, available[0].id);
  };

  const setMediaStatus = (incidentId, mediaId, status) => {
    if (!useMockData) {
      addToast({ type: 'info', message: 'Media review will connect when attachments API is available.' });
      return;
    }
    setIncidents((prev) =>
      prev.map((i) => (i.id === incidentId ? { ...i, media: i.media.map((m) => (m.id === mediaId ? { ...m, status } : m)) } : i)),
    );
    addLog(status === 'verified' ? 'Verified media' : 'Rejected media', 'Incidents', `Media ${mediaId} ${status}.`, incidentId);
  };

  const saveTeam = async (team, editing = false) => {
    if (!useMockData) {
      const exists = editing || teams.some((t) => t.id === team.id);
      try {
        const payload = mapUiTeamToApiPayload(team);
        if (exists) {
          const updated = await updateTeamApi(team.id, payload);
          setTeams((prev) => prev.map((t) => (t.id === team.id ? updated : t)));
        } else {
          const created = await createTeamApi(payload);
          setTeams((prev) => [...prev, created]);
        }
        addLog(
          exists ? 'Edited team' : 'Created team',
          'Teams',
          `${exists ? 'Updated' : 'Created'} team ${team.name}.`,
          null,
          team.id,
        );
        addToast({ type: 'success', message: `${exists ? 'Updated' : 'Created'} team ${team.name}` });
      } catch (err) {
        addToast({ type: 'error', message: toUserFacingMessage(err) || 'Team save failed' });
        throw err;
      }
      return;
    }
    const exists = teams.some((t) => t.id === team.id);
    setTeams((prev) => (exists ? prev.map((t) => (t.id === team.id ? team : t)) : [...prev, team]));
    addLog(exists ? 'Edited team' : 'Created team', 'Teams', `${exists ? 'Updated' : 'Created'} team ${team.name}.`);
  };

  const setTeamStatus = async (teamId, status) => {
    if (!useMockData) {
      try {
        await updateTeamApi(teamId, { availability: mapUiStatusToAvailability(status) });
        await refreshTeams();
        const team = teams.find((t) => t.id === teamId);
        addLog('Updated availability', 'Teams', `${team?.name} set to ${status.replace('_', ' ')}.`, null, teamId);
        addToast({ type: 'success', message: 'Team availability updated' });
      } catch (err) {
        addToast({ type: 'error', message: toUserFacingMessage(err) || 'Update failed' });
      }
      return;
    }
    setTeams((prev) => prev.map((t) => (t.id === teamId ? { ...t, status } : t)));
    const team = teams.find((t) => t.id === teamId);
    addLog('Updated availability', 'Teams', `${team?.name} set to ${status.replace('_', ' ')}.`);
  };

  const deleteTeam = async (teamId) => {
    if (useMockData) {
      setTeams((prev) =>
        prev.map((t) => (t.id === teamId ? { ...t, recordStatus: 'archived', archived: true } : t)),
      );
      return;
    }
    try {
      await deleteTeamApi(teamId);
      setTeams((prev) => prev.filter((t) => t.id !== teamId));
      addLog('Archived team', 'Teams', `Team archived and hidden from active roster.`, null, teamId);
      addToast({ type: 'success', message: 'Team archived' });
    } catch (err) {
      addToast({ type: 'error', message: toUserFacingMessage(err) || 'Failed to archive team' });
      throw err;
    }
  };

  const restoreTeam = async (teamId) => {
    if (useMockData) {
      setTeams((prev) =>
        prev.map((t) =>
          t.id === teamId ? { ...t, recordStatus: 'active', archived: false } : t,
        ),
      );
      return;
    }
    try {
      const restored = await restoreTeamApi(teamId);
      setTeams((prev) => {
        const without = prev.filter((t) => t.id !== teamId);
        return [restored, ...without];
      });
      addLog('Restored team', 'Teams', `Team restored to active roster.`, null, teamId);
      addToast({ type: 'success', message: 'Team restored' });
    } catch (err) {
      addToast({ type: 'error', message: toUserFacingMessage(err) || 'Failed to restore team' });
      throw err;
    }
  };

  const saveCenter = async (center, editing = false) => {
    if (!useMockData) {
      const exists = editing || centers.some((c) => c.id === center.id);
      try {
        if (exists) {
          const updated = await updateEvacuationCenterApi(center.id, center);
          setCenters((prev) => prev.map((c) => (c.id === center.id ? updated : c)));
        } else {
          const created = await createEvacuationCenterApi(center);
          setCenters((prev) => [...prev, created]);
        }
        addLog(
          exists ? 'Edited center' : 'Created center',
          'Evacuation',
          `${exists ? 'Updated' : 'Created'} ${center.name}.`,
          null,
          exists ? center.id : undefined,
        );
        addToast({ type: 'success', message: `${center.name} saved` });
      } catch (err) {
        addToast({ type: 'error', message: toUserFacingMessage(err) || 'Failed to save center' });
        throw err;
      }
      return;
    }
    const exists = centers.some((c) => c.id === center.id);
    setCenters((prev) => (exists ? prev.map((c) => (c.id === center.id ? center : c)) : [...prev, center]));
    addLog(exists ? 'Edited center' : 'Created center', 'Evacuation', `${exists ? 'Updated' : 'Created'} ${center.name}.`);
  };

  const deleteCenter = async (centerId) => {
    if (useMockData) {
      setCenters((prev) =>
        prev.map((c) => (c.id === centerId ? { ...c, recordStatus: 'archived', archived: true } : c)),
      );
      return;
    }
    try {
      await deleteEvacuationCenterApi(centerId);
      setCenters((prev) => prev.filter((c) => c.id !== centerId));
      addLog('Archived center', 'Evacuation', 'Evacuation center archived.', null, centerId);
      addToast({ type: 'success', message: 'Evacuation center archived' });
    } catch (err) {
      addToast({ type: 'error', message: toUserFacingMessage(err) || 'Failed to archive center' });
      throw err;
    }
  };

  const restoreCenter = async (centerId) => {
    if (useMockData) {
      setCenters((prev) =>
        prev.map((c) =>
          c.id === centerId ? { ...c, recordStatus: 'active', archived: false } : c,
        ),
      );
      return;
    }
    try {
      const restored = await restoreEvacuationCenterApi(centerId);
      setCenters((prev) => {
        const without = prev.filter((c) => c.id !== centerId);
        return [restored, ...without];
      });
      addLog('Restored center', 'Evacuation', 'Evacuation center restored.', null, centerId);
      addToast({ type: 'success', message: 'Evacuation center restored' });
    } catch (err) {
      addToast({ type: 'error', message: toUserFacingMessage(err) || 'Failed to restore center' });
      throw err;
    }
  };

  const setCenterStatus = async (centerId, status) => {
    if (!useMockData) {
      try {
        await patchEvacuationCenterApi(centerId, {
          availabilityStatus: uiCenterStatusToAvailability(status),
          lastVerifiedAt: new Date().toISOString(),
        });
        await refreshCenters();
        const center = centers.find((c) => c.id === centerId);
        pushNotification({
          type: 'center_status',
          title: 'Evacuation center status changed',
          message: `${center?.name} is now ${status.replace('_', ' ')}.`,
          severity: 'info',
          incidentId: null,
        });
        addLog('Changed status', 'Evacuation', `${center?.name} status set to ${status.replace('_', ' ')}.`, null, centerId);
        addToast({ type: 'success', message: 'Evacuation center status updated' });
      } catch (err) {
        addToast({ type: 'error', message: toUserFacingMessage(err) || 'Update failed' });
      }
      return;
    }
    const center = centers.find((c) => c.id === centerId);
    setCenters((prev) => prev.map((c) => (c.id === centerId ? { ...c, status, lastUpdated: nowIso() } : c)));
    pushNotification({ type: 'center_status', title: 'Evacuation center status changed', message: `${center?.name} is now ${status.replace('_', ' ')}.`, severity: 'info', incidentId: null });
    addLog('Changed status', 'Evacuation', `${center?.name} status set to ${status.replace('_', ' ')}.`);
  };

  const saveUser = async (user, editing = false) => {
    if (useMockData) {
      const exists = users.some((u) => u.id === user.id);
      setUsers((prev) => (exists ? prev.map((u) => (u.id === user.id ? user : u)) : [user, ...prev]));
      addLog(exists ? 'Edited user' : 'Created user', 'Users', `${exists ? 'Updated' : 'Created'} account for ${user.name}.`);
      return;
    }
    try {
      const existsOnServer = editing || users.some((u) => u.id === user.id);
      if (existsOnServer) {
        const updated = await updateUserApi(
          user.id,
          mapUiUserToUpdatePayload(user, user.password),
        );
        setUsers((prev) => prev.map((u) => (u.id === user.id ? updated : u)));
        addLog('Edited user', 'Users', `Updated account for ${updated.name}.`, null, user.id);
        addToast({ type: 'success', message: `${updated.name} updated` });
      } else {
        const created = await createUserApi(
          mapUiUserToCreatePayload(user, user.password),
        );
        setUsers((prev) => [created, ...prev]);
        addLog('Created user', 'Users', `Created account for ${created.name}.`, null, created.id);
        addToast({ type: 'success', message: `${created.name} created` });
      }
    } catch (err) {
      addToast({ type: 'error', message: toUserFacingMessage(err) || 'Failed to save user' });
      throw err;
    }
  };

  const deleteUser = async (userId) => {
    if (useMockData) {
      const user = users.find((u) => u.id === userId);
      setUsers((prev) =>
        prev.map((u) => (u.id === userId ? { ...u, status: 'archived' } : u)),
      );
      addLog('Archived user', 'Users', `Archived account of ${user?.name}.`);
      return;
    }
    const user = users.find((u) => u.id === userId);
    try {
      await deleteUserApi(userId);
      setUsers((prev) => prev.filter((u) => u.id !== userId));
      addLog('Archived user', 'Users', `Archived account of ${user?.name}.`, null, userId);
      addToast({ type: 'success', message: 'User archived' });
    } catch (err) {
      addToast({ type: 'error', message: toUserFacingMessage(err) || 'Failed to archive user' });
      throw err;
    }
  };

  const restoreUser = async (userId) => {
    if (useMockData) {
      setUsers((prev) =>
        prev.map((u) => (u.id === userId ? { ...u, status: 'active' } : u)),
      );
      return;
    }
    try {
      const restored = await restoreUserApi(userId);
      setUsers((prev) => {
        const without = prev.filter((u) => u.id !== userId);
        return [restored, ...without];
      });
      addLog('Restored user', 'Users', `Restored account for ${restored.name}.`, null, userId);
      addToast({ type: 'success', message: 'User restored' });
    } catch (err) {
      addToast({ type: 'error', message: toUserFacingMessage(err) || 'Failed to restore user' });
      throw err;
    }
  };

  const setUserStatus = async (userId, status) => {
    if (useMockData) {
      const user = users.find((u) => u.id === userId);
      setUsers((prev) => prev.map((u) => (u.id === userId ? { ...u, status } : u)));
      addLog('Changed user status', 'Users', `${user?.name} set to ${status}.`);
      return;
    }
    const user = users.find((u) => u.id === userId);
    try {
      const updated = await patchUserStatusApi(userId, status);
      setUsers((prev) => prev.map((u) => (u.id === userId ? updated : u)));
      addLog('Changed user status', 'Users', `${user?.name} set to ${status}.`, null, userId);
    } catch (err) {
      addToast({ type: 'error', message: toUserFacingMessage(err) || 'Failed to update status' });
      throw err;
    }
  };

  const addHistory = async (item) => {
    if (useMockData) {
      setHistory((prev) => [item, ...prev]);
      addLog('Created incident', 'History', `Encoded fire incident ${item.id} at ${item.location}.`, item.id);
      return;
    }
    try {
      const team = teams.find((t) => t.name === item.teamName);
      const { row, incidentId } = await createStaffEncodedIncidentApi(item, team?.id);
      await refreshHistory();
      addLog('Created incident', 'History', `Encoded fire incident ${row.id} at ${row.location}.`, incidentId);
      addToast({ type: 'success', message: `${row.id} added to history` });
    } catch (err) {
      addToast({ type: 'error', message: toUserFacingMessage(err) || 'Failed to create incident record' });
      throw err;
    }
  };

  const archiveIncident = async (recordId) => {
    if (useMockData) {
      setHistory((prev) =>
        prev.map((h) =>
          (h.recordId ?? h.id) === recordId ? { ...h, archived: true } : h,
        ),
      );
      setIncidents((prev) => prev.filter((i) => i.id !== recordId));
      addLog('Archived incident', 'History', 'Incident archived and hidden from active lists.', null, recordId);
      addToast({ type: 'success', message: 'Incident archived' });
      return;
    }
    try {
      await archiveIncidentApi(recordId);
      await Promise.all([refreshHistory(), refreshIncidents(), refreshTeams()]);
      addLog('Archived incident', 'History', 'Incident archived; active assignments cancelled.', null, recordId);
      addToast({ type: 'success', message: 'Incident archived' });
    } catch (err) {
      addToast({ type: 'error', message: toUserFacingMessage(err) || 'Failed to archive incident' });
      throw err;
    }
  };

  const restoreIncident = async (recordId) => {
    if (useMockData) {
      setHistory((prev) =>
        prev.map((h) =>
          (h.recordId ?? h.id) === recordId ? { ...h, archived: false } : h,
        ),
      );
      addToast({ type: 'success', message: 'Incident restored' });
      return;
    }
    try {
      const restored = await restoreIncidentApi(recordId);
      await refreshHistory();
      setHistory((prev) => {
        const without = prev.filter((h) => h.recordId !== recordId);
        return [restored, ...without];
      });
      addLog('Restored incident', 'History', `Restored ${restored.id}.`, null, recordId);
      addToast({ type: 'success', message: 'Incident restored' });
    } catch (err) {
      addToast({ type: 'error', message: toUserFacingMessage(err) || 'Failed to restore incident' });
      throw err;
    }
  };

  const markRead = async (id) => {
    if (useMockData) {
      setNotifications((prev) => prev.map((n) => (n.id === id ? { ...n, read: true } : n)));
      return;
    }
    try {
      await markNotificationReadApi(id);
      setNotifications((prev) => prev.map((n) => (n.id === id ? { ...n, read: true } : n)));
    } catch (err) {
      addToast({ type: 'error', message: toUserFacingMessage(err) || 'Failed to mark read' });
    }
  };
  const markAllRead = async () => {
    if (useMockData) {
      setNotifications((prev) => prev.map((n) => ({ ...n, read: true })));
      return;
    }
    try {
      await markAllNotificationsReadApi();
      setNotifications((prev) => prev.map((n) => ({ ...n, read: true })));
    } catch (err) {
      addToast({ type: 'error', message: toUserFacingMessage(err) || 'Failed to mark all read' });
    }
  };

  const bulkRecords = async (entity, action, ids) => {
    if (useMockData) {
      if (action === 'archive') {
        const actions = {
          incidents: archiveIncident,
          teams: deleteTeam,
          centers: deleteCenter,
          users: deleteUser,
        };
        const succeeded = [];
        const failed = [];
        for (const id of ids) {
          try {
            await actions[entity](id);
            succeeded.push(id);
          } catch (error) {
            failed.push({ id, message: error.message || 'Archive failed' });
          }
        }
        return { succeeded, failed };
      }
      const selected = new Set(ids);
      if (entity === 'incidents') {
        setIncidents((prev) => prev.filter((row) => !selected.has(row.id)));
        setHistory((prev) => prev.filter((row) => !selected.has(row.recordId ?? row.id)));
      }
      if (entity === 'teams') setTeams((prev) => prev.filter((row) => !selected.has(row.id)));
      if (entity === 'centers') setCenters((prev) => prev.filter((row) => !selected.has(row.id)));
      if (entity === 'users') setUsers((prev) => prev.filter((row) => !selected.has(row.id)));
      return { succeeded: ids, failed: [] };
    }
    const result = await bulkRecordsApi(entity, action, ids);
    if (result.succeeded.length) {
      if (entity === 'incidents') await Promise.all([refreshIncidents(), refreshHistory(), refreshTeams()]);
      if (entity === 'teams') await refreshTeams();
      if (entity === 'centers') await refreshCenters();
      if (entity === 'users') await refreshUsers();
    }
    return result;
  };

  const unreadCount = useMemo(() => notifications.filter((n) => !n.read).length, [notifications]);

  const value = {
    incidentsVersion,
    incidents,
    teams: teamsForUi,
    centers,
    users,
    logs,
    notifications,
    history,
    currentUser,
    unreadCount,
    useMockData,
    incidentsLoading,
    incidentsError,
    incidentsMeta,
    usersLoading,
    usersError,
    refreshIncidents,
    refreshTeams,
    refreshUsers,
    refreshCenters,
    refreshHistory,
    refreshNotifications,
    hydrateIncident,
    setIncidentStatus,
    assignTeam,
    retryDispatch,
    setMediaStatus,
    saveTeam,
    setTeamStatus,
    deleteTeam,
    restoreTeam,
    saveCenter,
    deleteCenter,
    restoreCenter,
    setCenterStatus,
    saveUser,
    deleteUser,
    restoreUser,
    setUserStatus,
    addHistory,
    archiveIncident,
    restoreIncident,
    bulkRecords,
    markRead,
    markAllRead,
    addLog,
  };

  return <AppDataContext.Provider value={value}>{children}</AppDataContext.Provider>;
}

export function useAppData() {
  const ctx = useContext(AppDataContext);
  if (!ctx) throw new Error('useAppData must be used within AppDataProvider');
  return ctx;
}
