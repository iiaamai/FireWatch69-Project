import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:responder_mobile/services/mapbox_directions_service.dart';

void main() {
  const origin = (longitude: 120.975, latitude: 14.615);
  const destination = (longitude: 120.97, latitude: 14.61);

  test('requests longitude then latitude and parses GeoJSON route', () async {
    final service = MapboxDirectionsService(accessToken: 'pk.test', client: MockClient((request) async {
      expect(request.url.path, contains('120.975,14.615;120.97,14.61'));
      expect(request.url.queryParameters['geometries'], 'geojson');
      return http.Response(jsonEncode({
        'code': 'Ok',
        'routes': [{
          'distance': 900,
          'duration': 180,
          'geometry': {'coordinates': [[120.975, 14.615], [120.97, 14.61]]},
        }],
      }), 200);
    }));
    final route = await service.route(origin: origin, destination: destination);
    expect(route.coordinates.first, origin);
    expect(route.coordinates.last, destination);
    expect(route.distanceMeters, 900);
    expect(route.durationSeconds, 180);
  });

  test('rejects malformed coordinates and negative duration', () async {
    final service = MapboxDirectionsService(accessToken: 'pk.test', client: MockClient((_) async => http.Response(jsonEncode({
      'code': 'Ok', 'routes': [{
        'distance': 900, 'duration': -1,
        'geometry': {'coordinates': [[120.975, 14.615], [181, 14.61]]},
      }],
    }), 200)));
    await expectLater(service.route(origin: origin, destination: destination), throwsA(isA<DirectionsException>()));
  });

  test('missing public token is an explicit unavailable state', () async {
    final service = MapboxDirectionsService(accessToken: '', client: MockClient((_) async => http.Response('', 500)));
    await expectLater(service.route(origin: origin, destination: destination), throwsA(isA<DirectionsException>()));
  });
}
