import '../models/models.dart';
import '../utils/incident_api_map.dart';
import 'http_client.dart';

class IncidentApiService {
  IncidentApiService({HttpClient? http}) : _http = http ?? HttpClient();

  final HttpClient _http;

  Future<List<Incident>> fetchPublicIncidents({String? tokenUserId}) async {
    final body = await _http.getJson(
      '/incidents',
      query: {'page': '1', 'limit': '50', 'scope': 'public'},
      auth: tokenUserId != null,
    );
    final rows = body['data']['incidents'] as List<dynamic>? ?? [];
    return rows
        .map(
          (row) => mapApiIncidentToUi(
            row as Map<String, dynamic>,
            currentUserId: tokenUserId,
          ),
        )
        .toList();
  }

  /// Loads only notification references belonging to the authenticated resident.
  Future<Set<String>> fetchNotifiedIncidentIds() async {
    final ids = <String>{};
    var page = 1;
    var totalPages = 1;
    do {
      final body = await _http.getJson(
        '/notifications',
        query: {'page': '$page', 'limit': '100'},
      );
      final rows = body['data']['notifications'] as List<dynamic>? ?? [];
      for (final row in rows.whereType<Map>()) {
        final id = row['relatedIncident'];
        if (id is String && id.isNotEmpty) ids.add(id);
      }
      final meta = body['meta'];
      totalPages = meta is Map ? (meta['totalPages'] as int? ?? page) : page;
      page++;
      if (rows.isEmpty) break;
    } while (page <= totalPages);
    return ids;
  }

  Future<Incident?> fetchNotifiedMapIncident(
    String id, {
    required String userId,
  }) async {
    try {
      final body = await _http.getJson('/incidents/$id');
      return mapApiIncidentToUi(
        body['data']['incident'] as Map<String, dynamic>,
        currentUserId: userId,
      );
    } on ApiException catch (error) {
      if (error.statusCode == 403 || error.statusCode == 404) return null;
      rethrow;
    }
  }

  Future<List<Incident>> fetchPublicIncidentsAnonymous() async {
    final body = await _http.getJson(
      '/incidents',
      query: {'page': '1', 'limit': '50'},
      auth: false,
    );
    final rows = body['data']['incidents'] as List<dynamic>? ?? [];
    return rows
        .map((row) => mapApiIncidentToUi(row as Map<String, dynamic>))
        .toList();
  }

  Future<List<Incident>> fetchMyIncidents(String userId) async {
    final body = await _http.getJson(
      '/incidents',
      query: {'page': '1', 'limit': '50', 'scope': 'mine'},
    );
    final rows = body['data']['incidents'] as List<dynamic>? ?? [];
    return rows
        .map(
          (row) => mapApiIncidentToUi(
            row as Map<String, dynamic>,
            currentUserId: userId,
          ),
        )
        .toList();
  }

  Future<Incident> fetchIncidentDetail(String id, {String? userId}) async {
    final body = await _http.getJson('/incidents/$id', auth: userId != null);
    final incidentJson = body['data']['incident'] as Map<String, dynamic>;
    List<IncidentUpdate> updates = [];
    try {
      final eventsBody = await _http.getJson(
        '/incidents/$id/events',
        query: {'page': '1', 'limit': '20'},
        auth: userId != null,
      );
      updates = mapApiEventsToUpdates(
        eventsBody['data']['events'] as List<dynamic>? ?? [],
      );
    } catch (_) {
      updates = [];
    }
    if (updates.isEmpty) {
      updates = [
        IncidentUpdate(
          status: statusFromApi(incidentJson['status'] as String?),
          timeLabel: formatRelativeAgo(
            DateTime.tryParse(incidentJson['reportedAt'] as String? ?? ''),
          ),
          message: 'Incident record on file.',
        ),
      ];
    }
    return mapApiIncidentToUi(
      incidentJson,
      currentUserId: userId,
      updates: updates,
    );
  }

  Future<List<Map<String, dynamic>>> fetchOwnedIncidentResponderLocations(
    String incidentId,
  ) async {
    final body = await _http.getJson(
      '/tracking/residents/me/incidents/$incidentId/responders',
    );
    final rows = body['data']['locations'] as List<dynamic>? ?? [];
    return rows.map((row) => Map<String, dynamic>.from(row as Map)).toList();
  }

  Future<Incident> submitResidentReport({
    required String userId,
    required ReportDraft draft,
  }) async {
    final address = draft.location.trim();
    final body = await _http.postJson(
      '/incidents',
      body: {
        'reportSource': 'resident_app',
        'incidentType': 'structure_fire',
        'description': draft.notes?.trim().isNotEmpty == true
            ? draft.notes!.trim()
            : 'Resident SOS fire report.',
        'severity': 'high',
        'location': {
          'type': 'Point',
          'coordinates': [draft.mapPoint.longitude, draft.mapPoint.latitude],
        },
        if (address.isNotEmpty) 'addressText': address,
      },
    );
    final json = body['data']['incident'] as Map<String, dynamic>;
    return mapApiIncidentToUi(json, currentUserId: userId);
  }

  Future<GuestReportResult> submitGuestReport(ReportDraft draft) async {
    final address = draft.location.trim();
    final body = await _http.postJson(
      '/incidents',
      auth: false,
      body: {
        'reportSource': 'guest_app',
        'incidentType': 'structure_fire',
        'description': draft.notes?.trim().isNotEmpty == true
            ? draft.notes!.trim()
            : 'Guest fire report.',
        'severity': 'high',
        'location': {
          'type': 'Point',
          'coordinates': [draft.mapPoint.longitude, draft.mapPoint.latitude],
        },
        if (address.isNotEmpty) 'addressText': address,
        'reporterGuest': {
          'name': draft.reporterName?.trim().isNotEmpty == true
              ? draft.reporterName!.trim()
              : 'Guest',
          if (draft.reporterPhone != null &&
              draft.reporterPhone!.trim().isNotEmpty)
            'phone': draft.reporterPhone!.trim(),
          'label': 'Guest',
        },
      },
    );
    final json = body['data']['incident'] as Map<String, dynamic>;
    return GuestReportResult(
      incident: mapApiIncidentToUi(json),
      liveCredential: body['data']['guestLiveCredential'] is String
          ? body['data']['guestLiveCredential'] as String
          : null,
    );
  }

  Future<LiveAccess> requestLiveToken(
    String incidentId, {
    String? guestCredential,
  }) async {
    final body = await _http.postJson(
      '/incidents/$incidentId/live/token',
      auth: guestCredential == null,
      body: guestCredential == null
          ? {}
          : {'guestLiveCredential': guestCredential},
    );
    final data = body['data'] as Map<String, dynamic>;
    return LiveAccess(
      url: data['url'] as String,
      token: data['token'] as String,
    );
  }
}

class GuestReportResult {
  const GuestReportResult({
    required this.incident,
    required this.liveCredential,
  });

  final Incident incident;
  final String? liveCredential;
}

class LiveAccess {
  const LiveAccess({required this.url, required this.token});

  final String url;
  final String token;
}
