import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:responder_mobile/services/mapbox_directions_service.dart';
import 'package:responder_mobile/services/http_client.dart';
import 'package:responder_mobile/services/responder_api_service.dart';
import 'package:responder_mobile/state/responder_app_state.dart';

const _channel = MethodChannel('firewatch/responder_location');
const _incident = 'synthetic-incident';
const _assignment = 'synthetic-assignment';

class _Assignments extends AssignmentApiService {
  var status = 'assigned';
  var departures = 0;
  bool fail = false;

  @override
  Future<List<Map<String, dynamic>>> fetchAssignments({int page = 1, int limit = 50}) async => [
    {'id': _assignment, 'incidentId': _incident, 'status': status},
  ];

  @override
  Future<Map<String, dynamic>> depart(String assignmentId) async {
    expect(assignmentId, _assignment);
    departures++;
    if (fail) throw ApiException('Offline', statusCode: 0);
    status = 'en_route';
    return {'assignment': {'id': assignmentId, 'status': status}};
  }
}

class _Incident extends ResponderIncidentApiService {
  @override
  Future<Map<String, dynamic>> fetchIncident(String id) async => {
    'id': _incident,
    'incidentCode': 'TEST-FIRE',
    'status': 'dispatched',
    'location': {'type': 'Point', 'coordinates': [120.97, 14.61]},
  };

  @override
  Future<List<Map<String, dynamic>>> fetchEvents(String id, {int limit = 30}) async => [];
}

class _Inbox extends NotificationApiService {
  @override
  Future<List<Map<String, dynamic>>> fetchNotifications({int page = 1, int limit = 50}) async => [];
}

class _Tracking extends ResponderTrackingApiService {
  @override
  Future<void> send({required String incidentId, required String assignmentId, required Map<String, dynamic> fix}) async {}

  @override
  Future<void> publishRoute({required String incidentId, required String assignmentId, required List<List<double>> coordinates, required double distanceMeters, required double durationSeconds, DateTime? originCapturedAt, String? routeId}) async {}
}

Future<ResponderAppState> _state(http.Client client, {DateTime Function()? clock, _Assignments? assignments}) async {
  dotenv.testLoad(fileInput: 'USE_MOCK=false');
  final state = ResponderAppState(
    assignmentApi: assignments ?? _Assignments(),
    incidentApi: _Incident(),
    notificationApi: _Inbox(),
    trackingApi: _Tracking(),
    navigationClock: clock,
    directions: MapboxDirectionsService(client: client, accessToken: 'pk.synthetic'),
  );
  state.signedIn = true;
  state.permissionLiveLocation = false; // No shared-location requests in this fixture.
  await state.refreshLiveData();
  return state;
}

http.Response _route() => http.Response(jsonEncode({
  'code': 'Ok',
  'routes': [{
    'distance': 900,
    'duration': 180,
    'geometry': {'coordinates': [[120.98, 14.6], [120.97, 14.61]]},
  }],
}), 200);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  tearDown(() => messenger.setMockMethodCallHandler(_channel, null));

  test('preview and resume do not depart; explicit departure retries independently of GPS', () async {
    final assignments = _Assignments()..fail = true;
    final app = await _state(MockClient((_) async => throw StateError('Directions must not run with GPS off')),
        assignments: assignments);
    addTearDown(app.dispose);
    app.permissionGps = false;
    await app.previewNavigation(_incident);
    await app.resumeNavigation(_incident);
    expect(assignments.departures, 0);
    await app.startNavigation(_incident);
    await Future<void>.delayed(Duration.zero);
    expect(assignments.departures, 1);
    expect(app.departureError, isNotNull);
    expect(app.hasDeparted(_incident), isFalse);
    assignments.fail = false;
    await app.confirmDeparture(_incident);
    expect(app.hasDeparted(_incident), isTrue);
    await app.startNavigation(_incident);
    expect(assignments.departures, 2);
  });

  test('opening navigation shows locating and requests Directions after delayed fix', () async {
    var fixes = 0;
    final secondFix = Completer<Map<String, Object?>>();
    final firstRequested = Completer<void>();
    messenger.setMockMethodCallHandler(_channel, (call) async {
      if (call.method == 'cancel') return null;
      fixes++;
      if (fixes == 1) {
        firstRequested.complete();
        return {'error': 'timeout'};
      }
      return secondFix.future;
    });
    final routeRequested = Completer<void>();
    final state = await _state(MockClient((request) async {
      expect(request.url.path, contains('120.98,14.6;120.97,14.61'));
      routeRequested.complete();
      return _route();
    }));
    addTearDown(state.dispose);
    await state.previewNavigation(_incident);
    await firstRequested.future;
    expect(state.navigationFindingLocation, isTrue);
    expect(state.navigationRoute, isNull);
    secondFix.complete({'latitude': 14.6, 'longitude': 120.98, 'accuracy': 20.0});
    await routeRequested.future.timeout(const Duration(seconds: 5));
    final routeReady = Completer<void>();
    void checkRoute() {
      if (state.navigationRoute != null && !routeReady.isCompleted) routeReady.complete();
    }
    state.addListener(checkRoute);
    checkRoute();
    await routeReady.future.timeout(const Duration(seconds: 5));
    state.removeListener(checkRoute);
    expect(fixes, 2);
    expect(state.navigationDrivingReady, isTrue);
    expect(state.navigationRoute?.distanceMeters, 900);
  });

  test('leaving navigation cancels acquisition and ignores a late usable fix', () async {
    final started = Completer<void>();
    final fix = Completer<Map<String, Object?>>();
    var cancelled = 0;
    var directions = 0;
    messenger.setMockMethodCallHandler(_channel, (call) async {
      if (call.method == 'cancel') {
        cancelled++;
        return null;
      }
      started.complete();
      return fix.future;
    });
    final state = await _state(MockClient((request) async {
      directions++;
      return _route();
    }));
    addTearDown(state.dispose);
    await state.previewNavigation(_incident);
    await started.future;
    state.endNavigation();
    fix.complete({'latitude': 14.6, 'longitude': 120.98, 'accuracy': 20.0});
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(cancelled, 1);
    expect(directions, 0);
    expect(state.navigationRoute, isNull);
    expect(state.navigationFindingLocation, isFalse);
    expect(state.navigationOpen, isFalse);
  });

  test('automatic rerouting keeps the last route after an error and replaces it after recovery', () async {
    var now = DateTime.utc(2026, 12, 31);
    var requests = 0;
    messenger.setMockMethodCallHandler(_channel, (_) async =>
        {'latitude': 14.6, 'longitude': 120.98, 'accuracy': 12.0});
    final state = await _state(MockClient((request) async {
      requests++;
      if (requests == 2) return http.Response('unavailable', 503);
      if (requests == 3) {
        expect(request.url.path, contains('120.985,14.6;120.97,14.61'));
        return http.Response(jsonEncode({
          'code': 'Ok',
          'routes': [{
            'distance': 1200, 'duration': 240,
            'geometry': {'coordinates': [[120.985, 14.6], [120.97, 14.61]]},
          }],
        }), 200);
      }
      return _route();
    }), clock: () => now);
    addTearDown(state.dispose);
    final ready = Completer<void>();
    state.addListener(() {
      if (state.navigationRoute != null && !state.navigationRouteLoading && !ready.isCompleted) ready.complete();
    });
    await state.previewNavigation(_incident);
    await ready.future.timeout(const Duration(seconds: 5));
    now = now.add(const Duration(seconds: 61));
    final sample = (
      capturedAt: now,
      fix: (point: (longitude: 120.985, latitude: 14.6), accuracyMeters: 10.0),
    );
    await state.refreshNavigationRoute(streamFix: sample);
    expect(state.navigationRoute?.distanceMeters, 900);
    expect(state.navigationRouteError, isNotNull);
    await state.refreshNavigationRoute(streamFix: sample);
    expect(requests, 2);
    now = now.add(const Duration(seconds: 61));
    await state.refreshNavigationRoute(streamFix: (capturedAt: now, fix: sample.fix));
    expect(state.navigationRoute?.durationSeconds, 240);
    expect(state.navigationRouteError, isNull);
  });
}
