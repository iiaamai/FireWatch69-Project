let ioInstance;

// Private invalidation only; the resident re-fetches its authorized report.
export function emitToIncidentOwner(incident) {
  if (!ioInstance || !incident?.reportedBy) return;
  ioInstance.to('resident:' + String(incident.reportedBy)).emit('resident:incident:changed', {
    incidentId: String(incident._id ?? incident.id),
  });
}

export function setIo(io) {
  ioInstance = io;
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
