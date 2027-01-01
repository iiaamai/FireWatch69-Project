import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:resident_mobile/models/models.dart';
import 'package:resident_mobile/screens/map_alerts_reports.dart';
import 'package:resident_mobile/services/auth_api_service.dart';
import 'package:resident_mobile/services/evacuation_api_service.dart';
import 'package:resident_mobile/services/http_client.dart';
import 'package:resident_mobile/services/incident_api_service.dart';
import 'package:resident_mobile/services/owned_incident_realtime.dart';
import 'package:resident_mobile/state/resident_app_state.dart';
import 'package:resident_mobile/utils/incident_api_map.dart';

Map<String, dynamic> row(
  String status, {
  bool assignments = true,
  String owner = 'owner',
}) => {
  'id': 'incident',
  'incidentCode': 'FW-1',
  'reportedBy': owner,
  'reportedAt': '2026-12-31T01:00:00Z',
  'updatedAt': '2026-12-31T02:30:00Z',
  'status': status,
  'severity': 'high',
  'location': {
    'type': 'Point',
    'coordinates': [120.97, 14.61],
  },
  'assignedTeamId': 'team-1',
  'teamName': 'Team A',
  'assignedTeamIds': assignments ? ['team-1', 'team-2'] : [],
  'assignments': assignments
      ? [
          {
            'id': 'a1',
            'teamId': 'team-1',
            'teamName': 'Team A',
            'status': 'en_route',
          },
          {
            'id': 'a2',
            'teamId': 'team-2',
            'teamName': 'Team B',
            'status': 'assigned',
          },
          {
            'id': 'a3',
            'teamId': 'historical',
            'teamName': 'Old team',
            'status': 'cancelled',
          },
        ]
      : [],
};

class FakeAuth extends AuthApiService {
  @override
  Future<Map<String, dynamic>> login(String email, String password) async => {};
  @override
  Future<Map<String, dynamic>> fetchMe() async => {
    'id': 'owner',
    'role': 'registered_resident',
    'fullName': 'Test Resident',
    'email': 'owner@example.invalid',
  };
  @override
  Future<String?> readToken() async => 'synthetic';
  @override
  Future<void> signOut() async {}
}

class FakeRealtime extends OwnedIncidentRealtime {
  void Function()? callback;
  bool online = true;
  int starts = 0;
  int stops = 0;
  @override
  bool get connected => online && callback != null;
  @override
  Future<void> ensureConnected({
    required Future<String?> Function() readToken,
    required void Function() onChanged,
  }) async {
    starts++;
    callback = onChanged;
  }

  @override
  void stop() {
    stops++;
    callback = null;
  }
}

class FakeIncidents extends IncidentApiService {
  String status = 'responding';
  bool hasAssignments = true;
  int reportReads = 0;
  int trackingReads = 0;
  Completer<List<Map<String, dynamic>>>? pendingLocation;
  @override
  Future<List<Incident>> fetchMyIncidents(String userId) async {
    expect(userId, 'owner');
    reportReads++;
    return [
      mapApiIncidentToUi(
        row(status, assignments: hasAssignments),
        currentUserId: userId,
      ),
    ];
  }

  @override
  Future<List<Incident>> fetchPublicIncidents({String? tokenUserId}) async => [
    mapApiIncidentToUi(row('submitted'), currentUserId: tokenUserId),
  ];
  @override
  Future<Set<String>> fetchNotifiedIncidentIds() async => {};
  @override
  Future<List<Map<String, dynamic>>> fetchOwnedIncidentResponderLocations(
    String incidentId,
  ) {
    expect(incidentId, 'incident');
    trackingReads++;
    return pendingLocation?.future ??
        Future.value([
          {
            'teamName': 'Team A',
            'coordinates': [120.98, 14.62],
          },
          {
            'teamName': 'Team B',
            'coordinates': [120.96, 14.60],
          },
        ]);
  }
}

class FakeEvacuation extends EvacuationApiService {
  @override
  Future<List<EvacCenter>> fetchCenters() async => [];
}

Future<void> settle() async =>
    Future<void>.delayed(const Duration(milliseconds: 10));

void main() {
  testWidgets(
    'tracking screen loads synthetic team positions and disposes without build mutations',
    (tester) async {
      final api = FakeIncidents();
      final state = ResidentAppState(incidentApi: api);
      state.role = AppRole.verified;
      state.myIncident = mapApiIncidentToUi(
        row('on_scene'),
        currentUserId: 'owner',
      );
      await tester.pumpWidget(
        ResidentScope(
          state: state,
          child: ScreenUtilInit(
            designSize: const Size(390, 844),
            builder: (_, _) => const MaterialApp(
              home: Scaffold(body: TrackingScreen(id: 'incident')),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(state.trackingResponderLocations.length, 2);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      expect(state.trackingResponderLocations, isEmpty);
      expect(tester.takeException(), isNull);
      state.dispose();
    },
  );
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    dotenv.testLoad(
      fileInput: 'USE_MOCK=false\nAPI_BASE_URL=http://localhost:3000/api',
    );
    SharedPreferences.setMockInitialValues({});
  });
  test(
    'maps active original and reinforcement teams and actual update time',
    () {
      final item = mapApiIncidentToUi(row('on_scene'), currentUserId: 'owner');
      expect(item.status, IncidentStatus.onScene);
      expect(item.team?.name, 'Team A');
      expect(item.activeTeamIds, ['team-1', 'team-2']);
      expect(item.lastUpdateLabel, isNot(item.reportedAtLabel));
      expect(item.isMine, isTrue);
      expect(
        mapApiIncidentToUi(
          row('closed'),
          currentUserId: 'owner',
        ).hasActiveResponse,
        isFalse,
      );
      expect(
        mapApiIncidentToUi(
          row('on_scene', assignments: false),
          currentUserId: 'owner',
        ).hasActiveResponse,
        isFalse,
      );
      expect(
        mapApiIncidentToUi(
          row('on_scene', owner: 'other'),
          currentUserId: 'owner',
        ).isMine,
        isFalse,
      );
    },
  );

  test('owner invalidations and fallback poll refresh status; closure clears all responder pins', () async {
    final api = FakeIncidents();
    final realtime = FakeRealtime();
    final client = HttpClient(
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'data': {'notifications': []},
          }),
          200,
        ),
      ),
    );
    final app = ResidentAppState(
      authApi: FakeAuth(),
      incidentApi: api,
      evacuationApi: FakeEvacuation(),
      ownedRealtime: realtime,
      nearbyHttp: client,
      ownedReportPollInterval: const Duration(milliseconds: 30),
    );
    addTearDown(app.dispose);
    await app.signInVerified('owner@example.invalid', 'synthetic');
    await settle();
    expect(app.getIncident('incident')?.status, IncidentStatus.responding);
    expect(app.canTrackOwnedIncident('incident'), isTrue);
    await app.openOwnedIncidentTracking('incident');
    expect(app.trackingResponderLocations.length, 2);
    api.pendingLocation = Completer();
    final snapshot = app.refreshOwnedIncidentTracking('incident');
    final incoming = {
      'trackingId': 'team-a-response',
      'incidentId': 'incident',
      'teamName': 'Team A',
      'coordinates': [120.97, 14.61],
      'capturedAt': '2026-12-31T10:45:02Z',
      'route': {'updatedAt': '2026-12-31T10:45:02Z', 'durationSeconds': 90},
    };
    realtime.onTracking!.call({'kind': 'route', 'row': incoming});
    realtime.onTracking!.call({'kind': 'route', 'row': {...incoming, 'incidentId': 'other'}});
    api.pendingLocation!.complete([
      {
        ...incoming,
        'coordinates': [120.96, 14.60],
        'capturedAt': '2026-12-31T10:45:01Z',
        'route': {'updatedAt': '2026-12-31T10:45:01Z', 'durationSeconds': 120},
      },
    ]);
    await snapshot;
    api.pendingLocation = null;
    expect(app.trackingResponderLocations.single['coordinates'], [120.97, 14.61]);
    expect(app.trackingResponderLocations.single['route']['durationSeconds'], 90);
    api.status = 'on_scene';
    realtime.callback!.call();
    await settle();
    expect(app.getIncident('incident')?.status, IncidentStatus.onScene);
    // No socket / push: foreground polling reconciles from authenticated REST.
    realtime.online = false;
    api.status = 'closed';
    await Future<void>.delayed(const Duration(milliseconds: 80));
    expect(app.getIncident('incident')?.status, IncidentStatus.closed);
    expect(app.canTrackOwnedIncident('incident'), isFalse);
    expect(app.trackingResponderLocations, isEmpty);
    final before = api.reportReads;
    app.setAppForeground(false);
    await Future<void>.delayed(const Duration(milliseconds: 70));
    expect(api.reportReads, before);
    expect(realtime.callback, isNull);
    app.setAppForeground(true);
    await settle();
    expect(api.reportReads, greaterThan(before));
  });

  test('leaving foreground drops late location result and blocks guest/unowned tracking', () async {
    final api = FakeIncidents();
    final realtime = FakeRealtime();
    final client = HttpClient(
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'data': {'notifications': []},
          }),
          200,
        ),
      ),
    );
    final app = ResidentAppState(
      authApi: FakeAuth(),
      incidentApi: api,
      evacuationApi: FakeEvacuation(),
      ownedRealtime: realtime,
      nearbyHttp: client,
    );
    addTearDown(app.dispose);
    await app.signInVerified('owner@example.invalid', 'synthetic');
    expect(app.canTrackOwnedIncident('unrelated'), isFalse);
    api.pendingLocation = Completer();
    final pending = app.openOwnedIncidentTracking('incident');
    await settle();
    app.setAppForeground(false);
    api.pendingLocation!.complete([
      {
        'coordinates': [120.97, 14.61],
      },
    ]);
    await pending;
    expect(app.trackingResponderLocations, isEmpty);
    app.role = AppRole.guest;
    expect(app.canTrackOwnedIncident('incident'), isFalse);
  });
}
