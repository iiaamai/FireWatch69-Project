import 'dart:async';

import '../models/models.dart';
import 'http_client.dart';
import 'responder_location_service.dart';

class AssignmentApiService {
  AssignmentApiService({HttpClient? http}) : _http = http ?? HttpClient();

  final HttpClient _http;

  Future<Map<String, dynamic>> depart(String assignmentId) async {
    final result = await _http.postJson('/teams/assignments/$assignmentId/depart');
    return Map<String, dynamic>.from(result['data'] as Map);
  }

  Future<List<Map<String, dynamic>>> fetchAssignments({int page = 1, int limit = 50}) async {
    final body = await _http.getJson(
      '/teams/assignments/list',
      query: {'page': '$page', 'limit': '$limit', 'view': 'active'},
    );
    final data = body['data'];
    if (data == null) {
      throw ApiException('Invalid assignments response');
    }
    final rows = data['assignments'] as List<dynamic>? ?? [];
    return rows.map((r) => Map<String, dynamic>.from(r as Map)).toList();
  }

  Future<Map<String, dynamic>> requestReinforcement(String assignmentId, {String? notes}) async {
    final body = await _http.patchJson(
      '/teams/assignments/$assignmentId/reinforcement',
      body: {
        if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
      },
    );
    return body['data']['assignment'] as Map<String, dynamic>;
  }
}

class ResponderTrackingApiService {
  ResponderTrackingApiService({HttpClient? http}) : _http = http ?? HttpClient();
  final HttpClient _http;
  final ResponderLocationService _location = ResponderLocationService();
  final _pendingWrites = <Completer<void>>{};
  void Function(Map<String, dynamic>)? onAccepted;

  void cancelWrites() {
    for (final write in _pendingWrites.toList()) {
      if (!write.isCompleted) write.complete();
    }
  }

  Future<void> _write(String path, Map<String, dynamic> body) async {
    final abort = Completer<void>();
    _pendingWrites.add(abort);
    final timer = Timer(const Duration(seconds: 8), () {
      if (!abort.isCompleted) abort.complete();
    });
    try {
      final result = await _http.postJson(path, body: body, abortTrigger: abort.future);
      final data = result['data'];
      if (!abort.isCompleted && data is Map && data['location'] is Map) {
        onAccepted?.call(Map<String, dynamic>.from(data['location'] as Map));
      }
    } finally {
      timer.cancel();
      _pendingWrites.remove(abort);
    }
  }

  Future<Map<String, dynamic>> capture() async {
    final fix = await _location.current();
    final capturedAt = _location.lastCapturedAt;
    if (fix == null || capturedAt == null) throw ApiException('Location unavailable or permission declined');
    return {'coordinates': [fix.point.longitude, fix.point.latitude], 'accuracyMeters': fix.accuracyMeters, 'capturedAt': capturedAt.toIso8601String()};
  }

  Future<void> send({required String incidentId, required String assignmentId, required Map<String, dynamic> fix}) async {
    await _write('/tracking/responders/me/location', {'incidentId': incidentId, 'assignmentId': assignmentId, ...fix});
  }

  Future<List<Map<String, dynamic>>> fetchIncident(String incidentId) async {
    final body = await _http.getJson('/tracking/incidents/$incidentId/responders');
    final rows = body['data']['locations'] as List<dynamic>? ?? [];
    return rows.map((row) => Map<String, dynamic>.from(row as Map)).toList();
  }

  Future<void> publishRoute({required String incidentId, required String assignmentId, required List<List<double>> coordinates, required double distanceMeters, required double durationSeconds, DateTime? originCapturedAt, String? routeId}) async {
    await _write('/tracking/responders/me/route', {
      'incidentId': incidentId,
      'assignmentId': assignmentId,
      'coordinates': coordinates,
      'distanceMeters': distanceMeters,
      'durationSeconds': durationSeconds,
      if (originCapturedAt != null) 'originCapturedAt': originCapturedAt.toIso8601String(),
      if (routeId != null) 'routeId': routeId,
    });
  }
}

class ResponderIncidentApiService {
  ResponderIncidentApiService({HttpClient? http}) : _http = http ?? HttpClient();

  final HttpClient _http;

  Future<Map<String, dynamic>> fetchLiveViewToken(String incidentId) async {
    final body = await _http.getJson('/incidents/$incidentId/live/token');
    return Map<String, dynamic>.from(body['data'] as Map);
  }

  Future<Map<String, dynamic>> fetchIncident(String id) async {
    final body = await _http.getJson('/incidents/$id');
    return body['data']['incident'] as Map<String, dynamic>;
  }

  Future<List<Map<String, dynamic>>> fetchEvents(String incidentId, {int limit = 30}) async {
    final body = await _http.getJson(
      '/incidents/$incidentId/events',
      query: {'page': '1', 'limit': '$limit'},
    );
    final rows = body['data']['events'] as List<dynamic>? ?? [];
    return rows.map((r) => Map<String, dynamic>.from(r as Map)).toList();
  }

  Future<Map<String, dynamic>> patchStatus(
    String incidentId, {
    required String status,
    String? note,
  }) async {
    final body = await _http.patchJson(
      '/incidents/$incidentId/status',
      body: {
        'status': status,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      },
    );
    return body['data']['incident'] as Map<String, dynamic>;
  }
}

class TeamApiService {
  TeamApiService({HttpClient? http}) : _http = http ?? HttpClient();

  final HttpClient _http;

  Future<Map<String, dynamic>> fetchTeamDetail(String teamId) async {
    final body = await _http.getJson('/teams/$teamId');
    return body['data'] as Map<String, dynamic>;
  }
}

class NotificationApiService {
  NotificationApiService({HttpClient? http}) : _http = http ?? HttpClient();

  final HttpClient _http;

  Future<List<Map<String, dynamic>>> fetchNotifications({int page = 1, int limit = 50}) async {
    final body = await _http.getJson(
      '/notifications',
      query: {'page': '$page', 'limit': '$limit', 'view': 'active'},
    );
    final rows = body['data']['notifications'] as List<dynamic>? ?? [];
    return rows.map((r) => Map<String, dynamic>.from(r as Map)).toList();
  }

  Future<void> markRead(String notificationId) async {
    await _http.patchJson('/notifications/$notificationId/read', body: {});
  }

  Future<void> markAllRead() async {
    await _http.patchJson('/notifications/read-all', body: {});
  }
}

String statusToApi(IncidentStatus status) {
  return switch (status) {
    IncidentStatus.responding => 'responding',
    IncidentStatus.onScene => 'on_scene',
    IncidentStatus.contained => 'contained',
    IncidentStatus.resolved => 'resolved',
    IncidentStatus.closed => 'closed',
    IncidentStatus.dispatched => 'dispatched',
    IncidentStatus.verified => 'verified',
    IncidentStatus.submitted => 'submitted',
  };
}

