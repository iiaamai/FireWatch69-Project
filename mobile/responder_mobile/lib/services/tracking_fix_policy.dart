import 'responder_location_service.dart';
import 'route_refresh_policy.dart';

bool acceptsTrackingFix(CapturedResponderFix sample, CapturedResponderFix? previous, DateTime now) {
  final age = now.difference(sample.capturedAt);
  if (age.isNegative || age > const Duration(seconds: 5)) return false;
  if (previous == null) return true;
  final elapsed = sample.capturedAt.difference(previous.capturedAt).inMilliseconds;
  if (elapsed <= 0) return false;
  if (elapsed >= 15000) return true;
  final distance = distanceMeters(previous.fix.point, sample.fix.point);
  return distance <= previous.fix.accuracyMeters + sample.fix.accuracyMeters + elapsed * .075;
}

bool trackingUploadDue(CapturedResponderFix sample, CapturedResponderFix? lastUpload) {
  if (lastUpload == null) return true;
  final moving = distanceMeters(lastUpload.fix.point, sample.fix.point) >= 8;
  return sample.capturedAt.difference(lastUpload.capturedAt) >=
      Duration(milliseconds: moving ? 2500 : 15000);
}
