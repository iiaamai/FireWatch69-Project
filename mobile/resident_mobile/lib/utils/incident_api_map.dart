import '../models/models.dart';
import '../models/incident_point.dart';

Severity severityFromApi(String? value) {
  return switch (value) {
    'critical' => Severity.critical,
    'high' => Severity.high,
    'medium' => Severity.medium,
    'low' => Severity.low,
    _ => Severity.high,
  };
}

String severityToApi(Severity severity) {
  return switch (severity) {
    Severity.critical => 'critical',
    Severity.high => 'high',
    Severity.medium => 'medium',
    Severity.low => 'low',
  };
}

IncidentStatus statusFromApi(String? value) {
  return switch (value) {
    'submitted' => IncidentStatus.submitted,
    'under_review' => IncidentStatus.underReview,
    'verified' => IncidentStatus.verified,
    'dispatched' => IncidentStatus.dispatched,
    'responding' => IncidentStatus.responding,
    'on_scene' => IncidentStatus.onScene,
    'contained' => IncidentStatus.contained,
    'resolved' => IncidentStatus.resolved,
    'closed' => IncidentStatus.closed,
    'rejected' => IncidentStatus.closed,
    _ => IncidentStatus.submitted,
  };
}

String _formatClock(DateTime dt) {
  final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
  final minute = dt.minute.toString().padLeft(2, '0');
  final period = dt.hour >= 12 ? 'PM' : 'AM';
  return '$hour:$minute $period';
}

String _formatCalendar(DateTime dt) {
  const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${weekdays[dt.weekday - 1]}, ${months[dt.month - 1]} ${dt.day}, ${dt.year}';
}

String formatRelativeAgo(DateTime? dt) {
  if (dt == null) return 'Recently';
  final diff = DateTime.now().difference(dt);
  if (diff.inMinutes < 1) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
  if (diff.inHours < 24) return '${diff.inHours} hr ago';
  return '${diff.inDays} d ago';
}

Incident mapApiIncidentToUi(Map<String, dynamic> json, {String? currentUserId, List<IncidentUpdate>? updates}) {
  final reportedRaw = json['reportedAt'] as String?;
  final reportedAt = reportedRaw != null ? DateTime.tryParse(reportedRaw) : null;
  final reportedBy = json['reportedBy'] as String?;
  final isMine = currentUserId != null && reportedBy != null && reportedBy == currentUserId;
  final updatedAt = DateTime.tryParse(json['updatedAt'] as String? ?? '') ?? reportedAt;
  final status = statusFromApi(json['status'] as String?);
  final assignments = (json['assignments'] as List? ?? const [])
      .whereType<Map>()
      .where((row) => const {'assigned', 'accepted', 'en_route', 'on_scene'}.contains(row['status']))
      .toList();
  final listedIds = (json['assignedTeamIds'] as List? ?? const []).whereType<String>();
  final ids = <String>{
    ...assignments.map((row) => row['teamId']).whereType<String>(),
    if (json['assignments'] == null) ...listedIds,
  }.where((id) => id.isNotEmpty).toList();
  final activeIds = status.isActive ? ids : <String>[];
  // The API returns assignment names, not a Team document. Do not invent a
  // station or ETA. Historical teamName alone must never unlock tracking.
  final primary = assignments.where((row) => row['teamId'] == json['assignedTeamId']).firstOrNull ?? assignments.firstOrNull;
  final primaryName = primary?['teamName'] as String? ?? json['teamName'] as String?;
  final team = activeIds.isEmpty ? null : ResponseTeamInfo(name: primaryName ?? 'Response team', station: '');

  return Incident(
    id: json['id'] as String,
    incidentCode: json['incidentCode'] as String? ?? '',
    addressText: (json['addressText'] as String?)?.trim().isNotEmpty == true
        ? json['addressText'] as String
        : 'Barangay 69, Tondo, Manila',
    area: 'Barangay 69, Tondo, Manila',
    severity: severityFromApi(json['severity'] as String?),
    status: status,
    reportedAtLabel: reportedAt != null ? _formatClock(reportedAt) : '—',
    reportedDateLabel: reportedAt != null ? _formatCalendar(reportedAt) : '—',
    reportedAgo: formatRelativeAgo(reportedAt),
    lastUpdateLabel: updatedAt != null ? _formatClock(updatedAt.toLocal()) : '—',
    distanceKm: 0.6,
    description: json['description'] as String? ?? '',
    updates: updates ??
        [
          IncidentUpdate(
            status: statusFromApi(json['status'] as String?),
            timeLabel: formatRelativeAgo(updatedAt),
            message: 'Incident record on file.',
          ),
        ],
    isMine: isMine,
    team: team,
    activeTeamIds: activeIds,
    mapPoint: incidentPointFromLocation(json["location"]),
    hasVideo: (json['media'] as List?)?.isNotEmpty == true,
  );
}

List<IncidentUpdate> mapApiEventsToUpdates(List<dynamic> events) {
  return events.map((raw) {
    final e = raw as Map<String, dynamic>;
    final occurred = DateTime.tryParse(e['occurredAt'] as String? ?? '');
    final newValue = e['newValue'];
    String? statusApi;
    if (newValue is Map) {
      statusApi = newValue['status'] as String?;
    }
    return IncidentUpdate(
      status: statusFromApi(statusApi),
      timeLabel: formatRelativeAgo(occurred),
      message: (e['note'] as String?)?.trim().isNotEmpty == true
          ? e['note'] as String
          : 'Status update',
    );
  }).toList();
}

/// Alert rows come from the signed-in recipient's notification references.
List<Incident> selectResidentMapIncidents({
  required Iterable<Incident> ownReports,
  required Iterable<Incident> recipientAlerts,
}) {
  final byId = <String, Incident>{};
  for (final incident in recipientAlerts) {
    if (incident.status.isActive && incident.mapPoint != null) {
      byId[incident.id] = incident;
    }
  }
  for (final incident in ownReports) {
    if (incident.isMine && incident.status.isActive && incident.mapPoint != null) {
      byId[incident.id] = incident;
    }
  }
  return byId.values.toList(growable: false);
}

FeedItem feedFromIncident(Incident incident) {
  return FeedItem(
    incidentId: incident.id,
    status: incident.status,
    timeLabel: incident.lastUpdateLabel,
    text: incident.description,
    mine: incident.isMine,
  );
}

EvacAvailability evacAvailabilityFromApi(String? value) {
  return switch (value) {
    'available' => EvacAvailability.available,
    'limited' => EvacAvailability.limited,
    'full' => EvacAvailability.full,
    'closed' => EvacAvailability.closed,
    _ => EvacAvailability.available,
  };
}

EvacCenter mapApiEvacToUi(Map<String, dynamic> json) {
  final capacity = (json['capacity'] as num?)?.toInt() ?? 0;
  final occupancy = (json['currentOccupancy'] as num?)?.toInt() ?? 0;
  return EvacCenter(
    id: json['id'] as String,
    name: json['centerName'] as String? ?? 'Evacuation center',
    addressText: json['addressText'] as String? ?? '',
    availability: evacAvailabilityFromApi(json['availabilityStatus'] as String?),
    capacity: capacity,
    occupancy: occupancy,
    distanceKm: 0.8,
    walkMin: 12,
  );
}

ResidentProfile profileFromApiUser(Map<String, dynamic> user) {
  final fullName = user['fullName'] as String? ?? 'Resident';
  final parts = fullName.split(' ');
  return ResidentProfile(
    firstName: parts.isNotEmpty ? parts.first : fullName,
    fullName: fullName,
    email: user['email'] as String? ?? '',
    phone: user['phoneNumber'] as String? ?? '',
    address: user['homeAddress'] as String? ?? '',
    verifiedSince: 'Verified',
  );
}
