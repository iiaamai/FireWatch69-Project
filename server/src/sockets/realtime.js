let ioInstance;

export function residentTrackingRow(row) {
  const { responderName, responderId, assignmentId, teamId, ...allowed } = row;
  return allowed;
}

export function emitTracking(incident, row, kind, assignedResponders) {
  if (!ioInstance) return;
  const { route, ...position } = row;
  const update = kind === 'route' ? row : {
    ...position,
    ...(route?.progress ? { routeProgress: { revision: route.revision, progress: route.progress } } : {}),
  };
  const payload = { kind, row: update };
  ioInstance.to('officials').emit('tracking:update', payload);
  if (assignedResponders.length) {
    ioInstance.to(assignedResponders.map((id) => 'responder:' + String(id))).emit('tracking:update', payload);
  }
  if (incident.reportedBy) {
    ioInstance.to('resident:' + String(incident.reportedBy)).emit('tracking:update', {
      kind, row: residentTrackingRow(update),
    });
  }
}

// Private invalidation only; the resident re-fetches its authorized report.
export function emitToIncidentOwner(incident) {
  if (!ioInstance || !incident) return;
  const event = { incidentId: String(incident._id ?? incident.id) };
  ioInstance.to('officials').emit('tracking:invalidate', event);
  if (!incident.reportedBy) return;
  ioInstance.to('resident:' + String(incident.reportedBy)).emit('tracking:invalidate', event);
  ioInstance.to('resident:' + String(incident.reportedBy)).emit('resident:incident:changed', {
    incidentId: String(incident._id ?? incident.id),
  });
}

export function setIo(io) {
  ioInstance = io;
}

export function disconnectAccountSockets(accountId) {
  ioInstance?.in('account:' + String(accountId)).disconnectSockets(true);
}

export function emitToOfficials(event, incident) {
  if (!ioInstance) return;
  ioInstance.to('officials').emit(event, {
    incidentId: String(incident._id ?? incident.id),
    incidentCode: incident.incidentCode,
    status: incident.status,
    severity: incident.severity,
    reportSource: incident.reportSource,
    reportedAt: incident.reportedAt,
  });
}

export function emitDeparture(incident, assignment, responders) {
  emitToIncidentOwner(incident);
  emitToOfficials('incident:updated', incident);
  if (ioInstance && responders.length) {
    ioInstance.to(responders.map((id) => 'responder:' + String(id))).emit('assignment:departed', {
      incidentId: String(incident._id), assignmentId: String(assignment._id),
      assignmentStatus: assignment.status, incidentStatus: incident.status,
    });
  }
}
