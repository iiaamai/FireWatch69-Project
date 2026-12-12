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

IncidentStatus statusFromApi(String? value) {
  return switch (value) {
    'submitted' => IncidentStatus.submitted,
    'under_review' => IncidentStatus.verified,
    'verified' => IncidentStatus.verified,
    'dispatched' => IncidentStatus.dispatched,
    'responding' => IncidentStatus.responding,
    'on_scene' => IncidentStatus.onScene,
    'contained' => IncidentStatus.contained,
    'resolved' => IncidentStatus.resolved,
    'closed' => IncidentStatus.closed,
    'rejected' => IncidentStatus.closed,
    _ => IncidentStatus.dispatched,
  };
}

String _formatClock(DateTime dt) {
  final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
  final minute = dt.minute.toString().padLeft(2, '0');
  final period = dt.hour >= 12 ? 'PM' : 'AM';
  return '$hour:$minute $period';
}

String formatRelativeAgo(DateTime? dt) {
  if (dt == null) return 'Recently';
  final diff = DateTime.now().difference(dt);
  if (diff.inMinutes < 1) return 'Just now';
  if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
  if (diff.inHours < 24) return '${diff.inHours} hr ago';
  return '${diff.inDays} d ago';
}

ResponderProfile profileFromApiUser(Map<String, dynamic> user) {
  final fullName = user['fullName'] as String? ?? 'Responder';
  final dept = user['departmentOrTeam'] as String? ?? 'Assigned unit';
  return ResponderProfile(
    fullName: fullName,
    rank: '',
    position: 'Firefighter / Responder',
    department: dept,
    station: dept,
    team: dept,
    email: user['email'] as String? ?? '',
    phone: user['phoneNumber'] as String? ?? '',
    badge: user['id'] as String? ?? '',
  );
}

List<IncidentUpdate> mapApiEventsToIncidentUpdates(List<Map<String, dynamic>> events) {
  return events.map((e) {
    final occurred = DateTime.tryParse(e['occurredAt'] as String? ?? '');
    final note = (e['note'] as String?)?.trim();
    final eventType = e['eventType'] as String? ?? 'update';
    return IncidentUpdate(
      text: note?.isNotEmpty == true ? note! : eventType.replaceAll('_', ' '),
      timeLabel: formatRelativeAgo(occurred),
      author: 'ERRS',
    );
  }).toList();
}

List<TimelineEvent> timelineFromUpdates(List<IncidentUpdate> updates, IncidentStatus status) {
  if (updates.isEmpty) {
    return [
      TimelineEvent(label: status.label, timeLabel: 'Now', detail: status.label),
    ];
  }
  return updates
      .take(8)
      .map((u) => TimelineEvent(label: u.text, timeLabel: u.timeLabel, detail: u.author))
      .toList();
}

AssignedIncident mapApiToAssignedIncident({
  required Map<String, dynamic> incidentJson,
  required String assignmentId,
  required List<IncidentUpdate> updates,
  Map<String, dynamic>? assignmentJson,
}) {
  final reportedRaw = incidentJson['reportedAt'] as String?;
  final reportedAt = reportedRaw != null ? DateTime.tryParse(reportedRaw) : null;
  final impact = incidentJson['impact'] as Map<String, dynamic>?;
  final structures = (impact?['structuresAffected'] as num?)?.toInt() ?? 0;
  final families = (impact?['familiesAffected'] as num?)?.toInt() ?? 0;
  final status = statusFromApi(incidentJson['status'] as String?);
  final teamName = incidentJson['teamName'] as String? ?? 'Assigned team';
  final address = (incidentJson['addressText'] as String?)?.trim();
  final landmark = (incidentJson['landmark'] as String?)?.trim();

  return AssignedIncident(
    id: incidentJson['id'] as String,
    assignmentId: assignmentId,
    mapPoint: assignmentId.isNotEmpty &&
            const {"assigned", "accepted", "en_route", "on_scene"}
                .contains(assignmentJson?["status"]) &&
            !status.isComplete
        ? incidentPointFromLocation(incidentJson["location"])
        : null,
    incidentCode: incidentJson['incidentCode'] as String? ?? '',
    addressText: address?.isNotEmpty == true ? address! : 'Barangay 69, Tondo, Manila',
    landmark: landmark?.isNotEmpty == true ? landmark! : '',
    severity: severityFromApi(incidentJson['severity'] as String?),
    status: status,
    distanceKm: 0.5,
    etaMin: 5,
    teamName: teamName,
    reportedAtLabel: reportedAt != null ? _formatClock(reportedAt) : '—',
    reportedAgo: formatRelativeAgo(reportedAt),
    structures: structures,
    families: families,
    alarm: severityFromApi(incidentJson['severity'] as String?).label,
    summary: incidentJson['description'] as String? ?? '',
    hazards: const [],
    timeline: timelineFromUpdates(updates, status),
    updates: updates,
    hasVideo: (incidentJson['media'] as List?)?.isNotEmpty == true,
    supportsLiveVideo: const ['resident_app', 'guest_app'].contains(incidentJson['reportSource']),
  );
}

AppNotification mapApiToNotification(
  Map<String, dynamic> json, {
  String incidentCodeFallback = '',
  String locationFallback = '',
}) {
  final created = DateTime.tryParse(json['createdAt'] as String? ?? '');
  final sevRaw = json['severity'] as String?;
  final severity = switch (sevRaw) {
    'critical' => Severity.critical,
    'high' => Severity.high,
    'medium' => Severity.medium,
    'low' => Severity.low,
    _ => Severity.medium,
  };
  final readAt = json['readAt'];
  final type = json['type'] as String? ?? 'alert';
  return AppNotification(
    id: json['id'] as String,
    type: type,
    incidentId: json['relatedIncident'] as String? ?? '',
    incidentCode: incidentCodeFallback,
    severity: severity,
    location: locationFallback,
    title: json['title'] as String? ?? 'Notification',
    message: json['body'] as String? ?? '',
    timeLabel: formatRelativeAgo(created),
    group: created != null && DateTime.now().difference(created).inHours < 24 ? 'Today' : 'Earlier',
    read: readAt != null,
    urgent: severity == Severity.critical || severity == Severity.high,
  );
}

FeedEvent feedFromNotification(AppNotification n) {
  FeedKind kind = FeedKind.updated;
  if (n.type.contains('assign')) kind = FeedKind.assigned;
  if (n.type.contains('reinforce')) kind = FeedKind.reinforcement;
  if (n.type.contains('status')) kind = FeedKind.status;
  return FeedEvent(
    id: 'feed-${n.id}',
    incidentId: n.incidentId,
    incidentCode: n.incidentCode.isNotEmpty ? n.incidentCode : '—',
    text: n.title,
    timeLabel: n.timeLabel,
    kind: kind,
  );
}

Reinforcement? reinforcementFromAssignment(Map<String, dynamic> assignment) {
  if (assignment['reinforcementRequested'] != true) return null;
  return Reinforcement(
    status: 'Requested',
    type: 'Reinforcement',
    reason: (assignment['reinforcementNotes'] as String?)?.trim().isNotEmpty == true
        ? assignment['reinforcementNotes'] as String
        : 'Additional support requested',
    personnel: 0,
  );
}

MemberStatus memberStatusFromTeamContext({
  required String? teamAvailability,
  required Map<String, dynamic>? activeAssignment,
}) {
  if (teamAvailability == 'unavailable') {
    return MemberStatus.unavailable;
  }
  if (activeAssignment != null) {
    return switch (activeAssignment['status'] as String?) {
      'on_scene' => MemberStatus.onScene,
      'en_route' => MemberStatus.responding,
      'accepted' => MemberStatus.dispatched,
      'assigned' => MemberStatus.dispatched,
      _ => MemberStatus.dispatched,
    };
  }
  if (teamAvailability == 'assigned') {
    return MemberStatus.dispatched;
  }
  return MemberStatus.available;
}

List<TeamMember> mapTeamDetailToMembers({
  required Map<String, dynamic> teamDetail,
  required String? currentUserId,
}) {
  final team = teamDetail['team'] as Map<String, dynamic>;
  final activeAssignment = teamDetail['activeAssignment'] as Map<String, dynamic>?;
  final leaderId = team['leader'] as String?;
  final memberUsers = (team['memberUsers'] as List<dynamic>? ?? [])
      .map((m) => Map<String, dynamic>.from(m as Map))
      .toList();
  final status = memberStatusFromTeamContext(
    teamAvailability: team['availability'] as String?,
    activeAssignment: activeAssignment,
  );
  final teamName = team['teamName'] as String? ?? 'Team';
  final department = team['department'] as String? ?? '';
  final assignmentCode = activeAssignment?['incidentId'] as String? ?? teamName;

  return memberUsers.map((user) {
    final id = user['id'] as String;
    return TeamMember(
      id: id,
      name: user['fullName'] as String? ?? 'Member',
      rank: id == leaderId ? 'Team Leader' : 'Member',
      role: id == leaderId ? 'Team Leader' : 'Firefighter / Responder',
      status: status,
      location: department,
      assignmentCode: assignmentCode,
      phone: user['phoneNumber'] as String? ?? '',
      isLeader: id == leaderId,
      isYou: currentUserId != null && id == currentUserId,
    );
  }).toList();
}

ResponderProfile profileWithTeamContext(ResponderProfile base, Map<String, dynamic> teamJson) {
  return ResponderProfile(
    fullName: base.fullName,
    rank: base.rank,
    position: base.position,
    department: (teamJson['department'] as String?)?.trim().isNotEmpty == true
        ? teamJson['department'] as String
        : base.department,
    station: (teamJson['department'] as String?)?.trim().isNotEmpty == true
        ? teamJson['department'] as String
        : base.station,
    team: teamJson['teamName'] as String? ?? base.team,
    email: base.email,
    phone: base.phone,
    badge: base.badge,
  );
}

List<FeedEvent> buildFeedFromAssignments(List<AssignedIncident> assignments) {
  return assignments.map((i) {
    FeedKind kind = FeedKind.assigned;
    if (i.status.isOnSceneBucket) kind = FeedKind.status;
    if (i.status.isComplete) kind = FeedKind.updated;
    return FeedEvent(
      id: 'feed-inc-${i.id}',
      incidentId: i.id,
      incidentCode: i.incidentCode,
      text: '${i.teamName} · ${i.status.label} · ${i.addressText}',
      timeLabel: i.reportedAgo,
      kind: kind,
    );
  }).toList();
}

List<FeedEvent> mergeFeedEvents(List<FeedEvent> primary, List<FeedEvent> secondary, {int maxItems = 16}) {
  final seen = <String>{};
  final merged = <FeedEvent>[];
  for (final event in [...primary, ...secondary]) {
    if (seen.add(event.id)) {
      merged.add(event);
    }
    if (merged.length >= maxItems) break;
  }
  return merged;
}
