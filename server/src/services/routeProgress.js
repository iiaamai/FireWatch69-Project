function angularDistance(a, b) {
  return Math.abs(((a - b + 540) % 360) - 180);
}

// Progress is measured in geometry meters. Directions distance and duration
// are scaled by the fraction of geometry left, so ETA remains an estimate.
export function advanceRoute(route, fix, previous, at) {
  const coordinates = route.coordinates;
  const old = route.progress;
  if (coordinates.length < 2 || fix.accuracyMeters > 35) return old;
  if (fix.speedMps != null && fix.speedMps < 0.4) return old;
  const scale = 111320 * Math.cos(fix.coordinates[1] * Math.PI / 180);
  const [longitude, latitude] = fix.coordinates;
  const local = ([lng, lat]) => [(lng - longitude) * scale, (lat - latitude) * 111320];
  const elapsed = previous ? Math.max(0, (at - previous.capturedAt) / 1000) : 0;
  const movement = previous ? Math.hypot(...local(previous.location.coordinates)) : 0;
  if (old && fix.speedMps == null && movement < Math.max(2, fix.accuracyMeters * 0.3)) return old;
  const prior = old?.meters ?? 0;
  const sinceProgress = old ? Math.max(elapsed, (at - new Date(old.capturedAt)) / 1000) : elapsed;
  const budget = Math.min(300, Math.max(25, sinceProgress * (fix.speedMps == null ? 20 : Math.max(4, fix.speedMps + 5)), movement + 15));
  const tolerance = Math.max(8, Math.min(28, fix.accuracyMeters + 5));
  const candidates = [];
  let total = 0;
  for (let segment = 0; segment < coordinates.length - 1; segment++) {
    const [x, y] = local(coordinates[segment]);
    const [endX, endY] = local(coordinates[segment + 1]);
    const dx = endX - x;
    const dy = endY - y;
    const length = Math.hypot(dx, dy);
    if (!length) continue;
    const fraction = Math.max(0, Math.min(1, -(x * dx + y * dy) / (length * length)));
    const meters = total + length * fraction;
    const offset = Math.hypot(x + dx * fraction, y + dy * fraction);
    const course = (Math.atan2(dx, dy) * 180 / Math.PI + 360) % 360;
    const headingOk = fix.courseDegrees == null || angularDistance(course, fix.courseDegrees) <= 65;
    if (offset <= tolerance && meters >= prior - 3 && meters <= prior + budget && headingOk) {
      candidates.push({ segment, fraction, meters, offset });
    }
    total += length;
  }
  candidates.sort((a, b) => a.offset - b.offset);
  const best = candidates[0];
  if (!best || best.meters <= prior || total <= 0 ||
      candidates.some((other) => Math.abs(other.meters - best.meters) > 22 && other.offset <= best.offset + tolerance * 0.55)) return old;
  const remaining = Math.max(0, 1 - best.meters / total);
  return {
    segment: best.segment, fraction: best.fraction, meters: best.meters, capturedAt: at,
    remainingDistanceMeters: route.distanceMeters * remaining,
    remainingDurationSeconds: route.durationSeconds * remaining,
  };
}
