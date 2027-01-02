import 'package:flutter_test/flutter_test.dart';
import 'package:responder_mobile/services/route_refresh_policy.dart';

void main() {
  const start = (longitude: 120.975, latitude: 14.615);
  const end = (longitude: 120.97, latitude: 14.61);
  const moved = (longitude: 120.977, latitude: 14.615);

  test('first route is allowed and automatic updates obey cooldown', () {
    expect(shouldRefreshRoute(fix: start, previousOrigin: null, route: const [], elapsed: Duration.zero), true);
    expect(shouldRefreshRoute(fix: moved, previousOrigin: start, route: const [start, end], elapsed: const Duration(seconds: 12)), false);
    expect(shouldRefreshRoute(fix: moved, previousOrigin: start, route: const [start, end], elapsed: const Duration(seconds: 61)), true);
  });

  test('on-route progress is not rerouting and heading smooths across north', () {
    expect(shouldRefreshRoute(fix: end, previousOrigin: start, route: const [start, end], elapsed: const Duration(seconds: 61)), false);
    expect(smoothCourse(359, 1), closeTo(359.9, 0.001));
    expect(smoothCourse(1, 359), closeTo(0.1, 0.001));
    final route = const [(longitude: 120.97, latitude: 14.61), (longitude: 120.971, latitude: 14.61)];
    expect(confidentlyReversing(route.first, route, 270, 5), isTrue);
    expect(confidentlyReversing(route.first, route, 90, 5), isFalse);
  });

  test('route deviation triggers refresh after cooldown; manual requests have a floor', () {
    expect(shouldRefreshRoute(fix: start, previousOrigin: start, route: const [start, end], elapsed: const Duration(seconds: 61)), false);
    expect(shouldRefreshRoute(fix: moved, previousOrigin: start, route: const [start, end], elapsed: const Duration(seconds: 61)), true);
    expect(shouldRefreshRoute(fix: start, previousOrigin: start, route: const [start, end], elapsed: const Duration(seconds: 10), manual: true), false);
    expect(shouldRefreshRoute(fix: start, previousOrigin: start, route: const [start, end], elapsed: const Duration(seconds: 16), manual: true), true);
  });
}
