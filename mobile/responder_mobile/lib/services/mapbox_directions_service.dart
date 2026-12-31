import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';

import '../models/incident_point.dart';

class DirectionsRoute {
  const DirectionsRoute({required this.coordinates, required this.distanceMeters, required this.durationSeconds});
  final List<IncidentPoint> coordinates;
  final double distanceMeters;
  final double durationSeconds;
}

class MapboxDirectionsService {
  MapboxDirectionsService({http.Client? client, this.accessToken}) : _client = client ?? http.Client();
  final http.Client _client;
  final String? accessToken;

  Future<DirectionsRoute> route({required IncidentPoint origin, required IncidentPoint destination, Future<void>? abortTrigger}) async {
    const buildToken = String.fromEnvironment('MAPBOX_ACCESS_TOKEN');
    final token = accessToken ?? (buildToken.trim().isNotEmpty
        ? buildToken.trim()
        : (dotenv.isInitialized ? (dotenv.env['MAPBOX_ACCESS_TOKEN'] ?? '').trim() : ''));
    if (!token.startsWith('pk.')) throw const DirectionsException('Routing is not configured.');
    final coordinates = '${origin.longitude},${origin.latitude};${destination.longitude},${destination.latitude}';
    final uri = Uri.https('api.mapbox.com', '/directions/v5/mapbox/driving-traffic/$coordinates', {
      'alternatives': 'false', 'overview': 'full', 'geometries': 'geojson', 'steps': 'false', 'access_token': token,
    });
    final response = await (abortTrigger == null
        ? _client.get(uri)
        : _client.send(http.AbortableRequest('GET', uri, abortTrigger: abortTrigger)).then(http.Response.fromStream))
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) throw const DirectionsException('Unable to calculate a route right now.');
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic> || decoded['code'] != 'Ok') throw const DirectionsException('The route response was invalid.');
    final body = decoded;
    final routes = body['routes'];
    if (routes is! List) throw const DirectionsException('The route response was invalid.');
    if (routes.isEmpty) throw const DirectionsException('No drivable route was found.');
    final route = routes.first;
    if (route is! Map<String, dynamic>) throw const DirectionsException('The route response was invalid.');
    final geometry = route['geometry'];
    if (geometry is! Map<String, dynamic> || geometry['coordinates'] is! List) throw const DirectionsException('The route response was invalid.');
    final rawCoordinates = geometry['coordinates'] as List;
    if (rawCoordinates.length < 2 || rawCoordinates.length > 2000) throw const DirectionsException('The route response was incomplete.');
    final points = <IncidentPoint>[];
    for (final raw in rawCoordinates) {
      if (raw is! List || raw.length < 2 || raw[0] is! num || raw[1] is! num) throw const DirectionsException('The route response was invalid.');
      final longitude = (raw[0] as num).toDouble();
      final latitude = (raw[1] as num).toDouble();
      if (!longitude.isFinite || !latitude.isFinite || longitude < -180 || longitude > 180 || latitude < -90 || latitude > 90) throw const DirectionsException('The route response was invalid.');
      points.add((longitude: longitude, latitude: latitude));
    }
    final distance = route['distance'];
    final duration = route['duration'];
    if (points.length < 2 || distance is! num || duration is! num || !distance.isFinite || !duration.isFinite || distance < 0 || duration < 0) {
      throw const DirectionsException('The route response was incomplete.');
    }
    return DirectionsRoute(coordinates: points, distanceMeters: distance.toDouble(), durationSeconds: duration.toDouble());
  }
}

class DirectionsException implements Exception {
  const DirectionsException(this.message);
  final String message;
  @override
  String toString() => message;
}
