import 'dart:math' as math;

import '../models/incident_point.dart';

double distanceMeters(IncidentPoint a, IncidentPoint b) {
  final meanLatitude = (a.latitude + b.latitude) * math.pi / 360;
  final dx = (a.longitude - b.longitude) * 111320 * math.cos(meanLatitude);
  final dy = (a.latitude - b.latitude) * 111320;
  return math.sqrt(dx * dx + dy * dy);
}

double distanceFromRouteMeters(IncidentPoint point, List<IncidentPoint> route) {
  if (route.isEmpty) return double.infinity;
  if (route.length == 1) return distanceMeters(point, route.first);
  var nearest = double.infinity;
  for (var index = 1; index < route.length; index++) {
    final start = route[index - 1];
    final end = route[index];
    final scale = math.cos(point.latitude * math.pi / 180);
    final ax = (start.longitude - point.longitude) * scale * 111320;
    final ay = (start.latitude - point.latitude) * 111320;
    final bx = (end.longitude - point.longitude) * scale * 111320;
    final by = (end.latitude - point.latitude) * 111320;
    final dx = bx - ax;
    final dy = by - ay;
    final lengthSquared = dx * dx + dy * dy;
    final t = lengthSquared == 0 ? 0.0 : (-ax * dx - ay * dy) / lengthSquared;
    final clamped = t.clamp(0.0, 1.0);
    nearest = math.min(nearest, math.sqrt(math.pow(ax + clamped * dx, 2) + math.pow(ay + clamped * dy, 2)));
  }
  return nearest;
}

bool shouldRefreshRoute({required IncidentPoint fix, required IncidentPoint? previousOrigin,
    required List<IncidentPoint> route, required Duration elapsed, bool manual = false}) {
  if (previousOrigin == null) return true;
  if (elapsed < Duration(seconds: manual ? 15 : 60)) return false;
  return manual || distanceMeters(fix, previousOrigin) >= 100 || distanceFromRouteMeters(fix, route) >= 80;
}
