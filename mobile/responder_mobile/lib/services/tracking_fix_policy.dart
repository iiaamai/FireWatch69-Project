import 'responder_location_service.dart';
import 'route_refresh_policy.dart';

bool acceptsTrackingFix(CapturedResponderFix sample, CapturedResponderFix? previous, DateTime now, {
  int? ageMs, int? elapsedMs,
}) {
  final age = ageMs ?? now.difference(sample.capturedAt).inMilliseconds;
  if (age < 0 || age > 5000) return false;
  if (previous == null) return true;
  final elapsed = elapsedMs ?? sample.capturedAt.difference(previous.capturedAt).inMilliseconds;
  if (elapsed <= 0) return false;
  if (elapsed < 3500 && sample.fix.accuracyMeters > previous.fix.accuracyMeters * 1.6 + 4) return false;
  if (elapsed >= 15000) return true;
  final distance = distanceMeters(previous.fix.point, sample.fix.point);
  return distance <= previous.fix.accuracyMeters + sample.fix.accuracyMeters + elapsed * .075;
}

bool trackingUploadDue(CapturedResponderFix sample, CapturedResponderFix? lastUpload, {bool? moving, int? elapsedMs}) {
  if (lastUpload == null) return true;
  final isMoving = moving ?? distanceMeters(lastUpload.fix.point, sample.fix.point) >= 8;
  return (elapsedMs ?? sample.capturedAt.difference(lastUpload.capturedAt).inMilliseconds) >=
      (isMoving ? 2400 : 15000);
}
