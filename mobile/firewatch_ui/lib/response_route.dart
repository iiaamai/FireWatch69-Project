typedef RoutePoint = ({double longitude, double latitude});

List<RoutePoint> remainingResponseLine(List<RoutePoint> line, Object? progress) {
  if (progress is! Map) return line;
  final segment = progress['segment'];
  final fraction = progress['fraction'];
  if (segment is! int || segment < 0 || segment + 1 >= line.length ||
      fraction is! num || !fraction.isFinite || fraction < 0 || fraction > 1) return line;
  final start = line[segment];
  final end = line[segment + 1];
  return [
    (
      longitude: start.longitude + (end.longitude - start.longitude) * fraction,
      latitude: start.latitude + (end.latitude - start.latitude) * fraction,
    ),
    ...line.skip(segment + 1),
  ];
}

Map<String, dynamic> mergeResponseRow(Map<String, dynamic> current, Map<String, dynamic> incoming) {
  int time(Object? value) => DateTime.tryParse(value?.toString() ?? '')?.millisecondsSinceEpoch ?? 0;
  final seq = incoming['sequence'];
  final oldSeq = current['sequence'];
  final newer = seq is num && oldSeq is num ? seq >= oldSeq :
      time(incoming['capturedAt']) >= time(current['capturedAt']);
  final merged = newer ? {...current, ...incoming} : {...current};
  final currentRoute = current['route'];
  final nextRoute = incoming['route'];
  Map? route = currentRoute is Map ? currentRoute : null;
  if (nextRoute is Map && (route == null || time(nextRoute['updatedAt']) > time(route['updatedAt']))) route = nextRoute;
  if (route == null) return merged;
  for (final update in [currentRoute, nextRoute, current['routeProgress'], incoming['routeProgress']]) {
    if (update is! Map || update['revision'] != route!['revision']) continue;
    final progress = update['progress'];
    final old = route['progress'];
    if (progress is Map && (old is! Map || (progress['meters'] as num? ?? 0) > (old['meters'] as num? ?? 0))) {
      route = {...route, 'progress': progress};
    }
  }
  return {...merged, 'route': route};
}
