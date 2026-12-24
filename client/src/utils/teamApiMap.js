import { lngLatToMapPosition } from '../data/seed/geo.js';
import { buildRoute, routeLength } from './geo.js';

const ASSIGNMENT_TO_TEAM_UI = {
  assigned: 'dispatched',
  accepted: 'dispatched',
  en_route: 'en_route',
  on_scene: 'on_scene',
};

function defaultPosition(team) {
  if (team.stationLocation?.coordinates) {
    return lngLatToMapPosition(team.stationLocation.coordinates);
  }
  return { x: 300, y: 250 };
}

export function mapApiTeamToUi(teamRow, incidentPosition = null) {
  const active = teamRow.activeAssignment ?? null;
  let status = 'available';
  if (teamRow.availability === 'unavailable') {
    status = 'unavailable';
  } else if (active) {
    status = ASSIGNMENT_TO_TEAM_UI[active.status] ?? 'dispatched';
  } else if (teamRow.availability === 'assigned') {
    status = 'dispatched';
  }

  const position = defaultPosition(teamRow);
  let route = [];
  let etaMin = null;
  if (active && incidentPosition) {
    route = buildRoute(position, incidentPosition);
    etaMin = Math.max(1, Math.ceil(routeLength(route, position) / 100));
  }

  return {
    id: teamRow.id,
    name: teamRow.teamName,
    callsign: teamRow.teamCode || '—',
    department: teamRow.department || '',
    leaderId: teamRow.leader,
    leaderUser: teamRow.leaderUser ?? null,
    memberUsers: teamRow.memberUsers ?? [],
    leader: teamRow.leaderUser?.fullName ?? '—',
    members: (teamRow.memberUsers ?? []).map((m) => ({
      id: m.id,
      name: m.fullName,
      email: m.email ?? '',
      role: m.id === teamRow.leader ? 'Team Leader' : 'Member',
    })),
    status,
    position,
    route,
    assignedIncidentId: active?.incidentId ?? null,
    etaMin,
    lastGps: teamRow.updatedAt ?? new Date().toISOString(),
    contact: teamRow.contactPhone ?? '',
    vehicle: teamRow.vehicleLabel ?? '',
    station: position,
    availability: teamRow.availability,
    _stationCoordinates: teamRow.stationLocation?.coordinates ?? null,
  };
}

export function mapUiTeamToApiPayload(uiTeam) {
  const coordinates = uiTeam._stationCoordinates ?? [120.972, 14.618];
  return {
    teamName: uiTeam.name,
    teamCode: uiTeam.callsign,
    department: uiTeam.department,
    contactPhone: uiTeam.contact,
    vehicleLabel: uiTeam.vehicle,
    leader: uiTeam.leaderId ?? null,
    members: uiTeam.members.map((member) => member.id),
    availability: mapUiStatusToAvailability(uiTeam.status),
    stationLocation: { type: 'Point', coordinates },
  };
}

export function enrichTeamsWithIncidentPositions(teams, incidents) {
  return teams.map((team) => {
    if (!team.assignedIncidentId) return team;
    const inc = incidents.find((i) => i.id === team.assignedIncidentId);
    if (!inc?.position) return team;
    const enriched = mapApiTeamToUi(
      {
        id: team.id,
        teamName: team.name,
        teamCode: team.callsign,
        department: team.department,
        leader: team.leaderId ?? null,
        leaderUser: team.leaderUser ?? null,
        memberUsers: team.memberUsers ?? [],
        members: [],
        availability: team.availability,
        stationLocation: team._stationCoordinates
          ? { type: 'Point', coordinates: team._stationCoordinates }
          : null,
        contactPhone: team.contact,
        vehicleLabel: team.vehicle,
        updatedAt: team.lastGps,
        activeAssignment: {
          incidentId: team.assignedIncidentId,
          status:
            team.status === 'on_scene'
              ? 'on_scene'
              : team.status === 'en_route'
                ? 'en_route'
                : 'assigned',
        },
      },
      inc.position,
    );
    return {
      ...enriched,
      leader: team.leader,
      members: team.members,
      leaderUser: team.leaderUser,
      memberUsers: team.memberUsers,
    };
  });
}

export function mapUiStatusToAvailability(uiStatus) {
  if (uiStatus === 'unavailable') return 'unavailable';
  if (uiStatus === 'available') return 'available';
  return 'assigned';
}
