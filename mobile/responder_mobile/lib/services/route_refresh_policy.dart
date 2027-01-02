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
    required List<IncidentPoint> route, required Duration elapsed,
    bool manual = false, bool confirmedDeviation = false}) {
  if (previousOrigin == null) return true;
  if (elapsed < const Duration(seconds: 15)) return false;
  return manual || confirmedDeviation || distanceFromRouteMeters(fix, route) >= 80;
}

double courseBetween(IncidentPoint from, IncidentPoint to) {
  final x = (to.longitude - from.longitude) * math.cos(from.latitude * math.pi / 180);
  return (math.atan2(x, to.latitude - from.latitude) * 180 / math.pi + 360) % 360;
}

double smoothCourse(double? previous, double next) {
  if (previous == null) return next;
  final delta = (next - previous + 540) % 360 - 180;
  return (previous + delta * .45 + 360) % 360;
}

double courseDifference(double a, double b) => ((a - b + 540) % 360 - 180).abs();

bool confidentlyReversing(IncidentPoint point, List<IncidentPoint> route, double course, double accuracy) {
  final nearby = <double>[];
  for (var index = 1; index < route.length; index++) {
    final segment = [route[index - 1], route[index]];
    if (distanceMeters(segment.first, segment.last) < 2) continue;
    if (distanceFromRouteMeters(point, segment) <= math.max(10, accuracy + 5)) {
      nearby.add(courseDifference(course, courseBetween(segment.first, segment.last)));
    }
  }
  return nearby.isNotEmpty && nearby.every((difference) => difference >= 130);
}

// Navigation without sharing can still hide confirmed traveled segments on
// this phone. Connected viewers use the server's authoritative progress.
Map<String, num>? privateRouteProgress({
  required List<IncidentPoint> route,
  required IncidentPoint fix,
  required double accuracy,
  required double? course,
  required double prior,
  required double distance,
  required double duration,
}) {
  final candidates = <({int segment, double fraction, double meters, double offset})>[];
  var total = 0.0;
  final scale = math.cos(fix.latitude * math.pi / 180) * 111320;
  for (var index = 1; index < route.length; index++) {
    final start = route[index - 1];
    final end = route[index];
    final x = (start.longitude - fix.longitude) * scale;
    final y = (start.latitude - fix.latitude) * 111320;
    final dx = (end.longitude - start.longitude) * scale;
    final dy = (end.latitude - start.latitude) * 111320;
    final squared = dx * dx + dy * dy;
    if (squared == 0) continue;
    final length = math.sqrt(squared);
    final fraction = (-(x * dx + y * dy) / squared).clamp(0.0, 1.0);
    final meters = total + fraction * length;
    final offset = math.sqrt(math.pow(x + fraction * dx, 2) + math.pow(y + fraction * dy, 2));
    total += length;
    if (meters <= prior || meters > prior + 100 || offset > math.max(8, accuracy + 5) ||
        (course != null && courseDifference(course, courseBetween(start, end)) > 65)) continue;
    candidates.add((segment: index - 1, fraction: fraction, meters: meters, offset: offset));
  }
  candidates.sort((left, right) => left.offset.compareTo(right.offset));
  if (candidates.isEmpty || total == 0) return null;
  final chosen = candidates.first;
  if (candidates.any((other) => (other.meters - chosen.meters).abs() > 22 &&
      other.offset <= chosen.offset + accuracy / 2)) return null;
  final ratio = 1 - chosen.meters / total;
  return {'segment': chosen.segment, 'fraction': chosen.fraction, 'meters': chosen.meters,
    'remainingDistanceMeters': distance * ratio, 'remainingDurationSeconds': duration * ratio};
}
