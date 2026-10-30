export function mapApiNotificationToUi(n) {
  return {
    id: n.id,
    type: n.type,
    title: n.title,
    message: n.body,
    timestamp: n.createdAt,
    severity: n.severity === 'medium' ? 'moderate' : n.severity,
    incidentId: n.relatedIncident,
    read: Boolean(n.readAt),
  };
}
