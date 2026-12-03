let ioInstance;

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
