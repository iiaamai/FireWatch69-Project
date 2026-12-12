import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_dotenv/flutter_dotenv.dart';

import '../models/incident_point.dart';

const _enabledOverride = String.fromEnvironment('MAP_BOUNDS_ENABLED');
const _geometryOverride = String.fromEnvironment('MAP_BOUNDS_GEOJSON');

typedef MapBounds = ({IncidentPoint southwest, IncidentPoint northeast, List<IncidentPoint> ring});

MapBounds? get configuredMapBounds => parseMapBounds(
  _enabledOverride.isNotEmpty ? _enabledOverride : dotenv.isInitialized ? dotenv.env['MAP_BOUNDS_ENABLED'] : null,
  _geometryOverride.isNotEmpty ? _geometryOverride : dotenv.isInitialized ? dotenv.env['MAP_BOUNDS_GEOJSON'] : null,
);

MapBounds? parseMapBounds(String? enabled, String? raw) {
  if (enabled?.trim().toLowerCase() != 'true' || raw == null || raw.trim().isEmpty) return null;
  try {
    final polygon = jsonDecode(raw);
    if (polygon is! Map || polygon['type'] != 'Polygon') return null;
    final coordinates = polygon['coordinates'];
    if (coordinates is! List || coordinates.length != 1) return null;
    final outer = coordinates.first;
    if (outer is! List || outer.length < 4 || outer.length > 2000) return null;
    final ring = <IncidentPoint>[];
    for (final position in outer) {
      final point = incidentPointFromLocation({'type': 'Point', 'coordinates': position});
      if (point == null || point.latitude.abs() > 85.05112878) return null;
      ring.add(point);
    }
    if (ring.first != ring.last) return null;
    final first = ring.first;
    var west = first.longitude, east = west, south = first.latitude, north = south, area = 0.0;
    for (var i = 0; i < ring.length - 1; i++) {
      final p = ring[i], q = ring[i + 1];
      west = math.min(west, p.longitude);
      east = math.max(east, p.longitude);
      south = math.min(south, p.latitude);
      north = math.max(north, p.latitude);
      area += (p.longitude - first.longitude) * (q.latitude - first.latitude) -
          (q.longitude - first.longitude) * (p.latitude - first.latitude);
    }
    if (area.abs() < 1e-12 || east - west >= 180 || north <= south) return null;
    return (southwest: (longitude: west, latitude: south), northeast: (longitude: east, latitude: north), ring: ring);
  } on FormatException {
    return null;
  }
}

bool pointWithinMapBounds(IncidentPoint point, MapBounds? bounds) {
  if (bounds == null) return true;
  final x = point.longitude, y = point.latitude;
  if (x < bounds.southwest.longitude || x > bounds.northeast.longitude ||
      y < bounds.southwest.latitude || y > bounds.northeast.latitude) return false;
  var inside = false;
  final ring = bounds.ring;
  for (var i = 0; i < ring.length - 1; i++) {
    final a = ring[i], b = ring[i + 1];
    final dx = b.longitude - a.longitude, dy = b.latitude - a.latitude;
    final cross = (x - a.longitude) * dy - (y - a.latitude) * dx;
    if (cross.abs() < 1e-12 && x >= math.min(a.longitude, b.longitude) && x <= math.max(a.longitude, b.longitude) &&
        y >= math.min(a.latitude, b.latitude) && y <= math.max(a.latitude, b.latitude)) return true;
    if ((a.latitude > y) != (b.latitude > y) && x < a.longitude + ((y - a.latitude) * dx) / dy) inside = !inside;
  }
  return inside;
}
