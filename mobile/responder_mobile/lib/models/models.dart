import 'incident_point.dart';

enum Severity { critical, high, medium, low }

extension SeverityUi on Severity {
  String get label => switch (this) {
        Severity.critical => 'Critical',
        Severity.high => 'High',
        Severity.medium => 'Moderate',
        Severity.low => 'Low',
      };
}

enum IncidentStatus {
  submitted,
  verified,
  dispatched,
  responding,
  onScene,
  contained,
  resolved,
  closed,
}

extension IncidentStatusUi on IncidentStatus {
  String get label => switch (this) {
        IncidentStatus.submitted => 'Reported',
        IncidentStatus.verified => 'Verified',
        IncidentStatus.dispatched => 'Dispatched',
        IncidentStatus.responding => 'En route',
        IncidentStatus.onScene => 'On scene',
        IncidentStatus.contained => 'Contained',
        IncidentStatus.resolved => 'Resolved',
        IncidentStatus.closed => 'Closed',
      };

  bool get isComplete =>
      this == IncidentStatus.resolved || this == IncidentStatus.closed;

  bool get isOnSceneBucket =>
      this == IncidentStatus.onScene || this == IncidentStatus.contained;

  bool get isEnRouteBucket => !isComplete && !isOnSceneBucket;
}

enum MemberStatus { available, dispatched, responding, onScene, unavailable }

extension MemberStatusUi on MemberStatus {
  String get label => switch (this) {
        MemberStatus.available => 'Available',
        MemberStatus.dispatched => 'Dispatched',
        MemberStatus.responding => 'En route',
        MemberStatus.onScene => 'On scene',
        MemberStatus.unavailable => 'Unavailable',
      };
}

enum AppTab { incidents, map, alerts, team, profile }

class IncidentUpdate {
  const IncidentUpdate({required this.text, required this.timeLabel, required this.author});

  final String text;
  final String timeLabel;
  final String author;
}

class TimelineEvent {
  const TimelineEvent({required this.label, required this.timeLabel, this.detail});

  final String label;
  final String timeLabel;
  final String? detail;
}

class AssignedIncident {
  const AssignedIncident({
    required this.id,
    required this.incidentCode,
    required this.addressText,
    required this.landmark,
    required this.severity,
    required this.status,
    required this.distanceKm,
    required this.etaMin,
    required this.teamName,
    required this.reportedAtLabel,
    required this.reportedAgo,
    required this.structures,
    required this.families,
    required this.alarm,
    required this.summary,
    required this.hazards,
    required this.timeline,
    required this.updates,
    this.hasVideo = false,
    this.mapPoint,
    this.supportsLiveVideo = false,
    this.assignmentId = '',
  });

  final String id;
  final String assignmentId;
  final String incidentCode;
  final String addressText;
  final String landmark;
  final Severity severity;
  final IncidentStatus status;
  final double distanceKm;
  final int etaMin;
  final String teamName;
  final String reportedAtLabel;
  final String reportedAgo;
  final int structures;
  final int families;
  final String alarm;
  final String summary;
  final List<String> hazards;
  final List<TimelineEvent> timeline;
  final List<IncidentUpdate> updates;
  final bool hasVideo;
  final IncidentPoint? mapPoint;

  IncidentPoint? get currentMapPoint => status.isComplete ? null : mapPoint;
  final bool supportsLiveVideo;

  AssignedIncident copyWith({IncidentStatus? status, List<TimelineEvent>? timeline}) {
    return AssignedIncident(
      id: id,
      assignmentId: assignmentId,
      incidentCode: incidentCode,
      addressText: addressText,
      landmark: landmark,
      severity: severity,
      status: status ?? this.status,
      distanceKm: distanceKm,
      etaMin: etaMin,
      teamName: teamName,
      reportedAtLabel: reportedAtLabel,
      reportedAgo: reportedAgo,
      structures: structures,
      families: families,
      alarm: alarm,
      summary: summary,
      hazards: hazards,
      timeline: timeline ?? this.timeline,
      updates: updates,
      hasVideo: hasVideo,
      mapPoint: mapPoint,
      supportsLiveVideo: supportsLiveVideo,
    );
  }
}

class TeamMember {
  const TeamMember({
    required this.id,
    required this.name,
    required this.rank,
    required this.role,
    required this.status,
    required this.location,
    required this.assignmentCode,
    required this.phone,
    required this.isLeader,
    this.isYou = false,
  });

  final String id;
  final String name;
  final String rank;
  final String role;
  final MemberStatus status;
  final String location;
  final String assignmentCode;
  final String phone;
  final bool isLeader;
  final bool isYou;
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.incidentId,
    required this.incidentCode,
    required this.severity,
    required this.location,
    required this.title,
    required this.message,
    required this.timeLabel,
    required this.group,
    required this.read,
    required this.urgent,
  });

  final String id;
  final String type;
  final String incidentId;
  final String incidentCode;
  final Severity severity;
  final String location;
  final String title;
  final String message;
  final String timeLabel;
  final String group;
  final bool read;
  final bool urgent;

  AppNotification copyWith({bool? read}) {
    return AppNotification(
      id: id,
      type: type,
      incidentId: incidentId,
      incidentCode: incidentCode,
      severity: severity,
      location: location,
      title: title,
      message: message,
      timeLabel: timeLabel,
      group: group,
      read: read ?? this.read,
      urgent: urgent,
    );
  }
}

enum FeedKind { assigned, updated, reassigned, severity, reinforcement, status }

class FeedEvent {
  const FeedEvent({
    required this.id,
    required this.incidentId,
    required this.incidentCode,
    required this.text,
    required this.timeLabel,
    this.kind = FeedKind.status,
  });

  final String id;
  final String incidentId;
  final String incidentCode;
  final String text;
  final String timeLabel;
  final FeedKind kind;
}

class Reinforcement {
  const Reinforcement({
    required this.status,
    required this.type,
    required this.reason,
    required this.personnel,
  });

  final String status;
  final String type;
  final String reason;
  final int personnel;
}

class ResponderProfile {
  const ResponderProfile({
    required this.fullName,
    required this.rank,
    required this.position,
    required this.department,
    required this.station,
    required this.team,
    required this.email,
    required this.phone,
    required this.badge,
  });

  final String fullName;
  final String rank;
  final String position;
  final String department;
  final String station;
  final String team;
  final String email;
  final String phone;
  final String badge;

  ResponderProfile copyWith({String? email, String? phone, String? fullName}) {
    return ResponderProfile(
      fullName: fullName ?? this.fullName,
      rank: rank,
      position: position,
      department: department,
      station: station,
      team: team,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      badge: badge,
    );
  }
}
