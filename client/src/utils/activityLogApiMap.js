const MODULE_TO_ENTITY = {
  Incidents: 'Incident',
  Responders: 'Assignment',
  Evacuation: 'EvacuationCenter',
  Users: 'User',
  Teams: 'Team',
  Auth: 'Auth',
  Reports: 'Report',
};

export function mapApiActivityLogToUi(log) {
  return {
    id: log.id,
    userName: log.actorName ?? 'System',
    action: log.action,
    module: log.entityType in MODULE_TO_ENTITY ? log.module ?? log.entityType : log.entityType,
    timestamp: log.occurredAt,
    incidentId: log.entityType === 'Incident' ? log.entityId : null,
    incidentCode: log.incidentCode ?? null,
    description: log.summary,
  };
}

// Server returns entityType; map to UI module label
export function mapApiActivityLogToUiRow(log) {
  const entityModule = {
    Incident: 'Incidents',
    Assignment: 'Responders',
    EvacuationCenter: 'Evacuation',
    User: 'Users',
    Team: 'Teams',
    Auth: 'Auth',
    Report: 'Reports',
  };
  return {
    id: log.id,
    userName: log.actorName ?? 'System',
    action: log.action,
    module: entityModule[log.entityType] ?? log.entityType,
    timestamp: log.occurredAt,
    incidentId: log.entityType === 'Incident' ? log.entityId : null,
    incidentCode: log.incidentCode ?? null,
    description: log.summary,
  };
}
