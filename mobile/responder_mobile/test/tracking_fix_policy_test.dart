import 'package:flutter_test/flutter_test.dart';
import 'package:responder_mobile/services/responder_location_service.dart';
import 'package:responder_mobile/services/tracking_fix_policy.dart';

void main() {
  final start = DateTime.utc(2026, 12, 31);
  CapturedResponderFix sample(int milliseconds, {double longitude = 120.97, double accuracy = 8}) => (
    capturedAt: start.add(Duration(milliseconds: milliseconds)),
    fix: (point: (latitude: 14.61, longitude: longitude), accuracyMeters: accuracy),
  );

  test('first usable fix is due, movement is limited, and jitter uses the heartbeat', () {
    final first = sample(0);
    expect(trackingUploadDue(first, null), isTrue);
    expect(trackingUploadDue(sample(2300, longitude: 120.9702), first), isFalse);
    expect(trackingUploadDue(sample(2500, longitude: 120.9702), first), isTrue);
    expect(trackingUploadDue(sample(14999, longitude: 120.97001), first), isFalse);
    expect(trackingUploadDue(sample(15000, longitude: 120.97001), first), isTrue);
    expect(trackingUploadDue(sample(2500, longitude: 120.97001), first, moving: true), isTrue);
  });

  test('rejects late, repeated, future and unrealistically jumping fixes', () {
    final current = sample(1000);
    final now = start.add(const Duration(seconds: 2));
    expect(acceptsTrackingFix(sample(1500, longitude: 120.9701), current, now), isTrue);
    expect(acceptsTrackingFix(sample(1500, longitude: 121), current, now), isFalse);
    expect(acceptsTrackingFix(current, current, now), isFalse);
    expect(acceptsTrackingFix(sample(3000), current, now), isFalse);
    expect(acceptsTrackingFix(current, null, now.add(const Duration(seconds: 6))), isFalse);
    expect(acceptsTrackingFix(sample(1500, accuracy: 90), current, now), isFalse);
    expect(acceptsTrackingFix(sample(1500), current, now.add(const Duration(minutes: 1)), ageMs: 1000, elapsedMs: 500), isTrue);
  });
}
