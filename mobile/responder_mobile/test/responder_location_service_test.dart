import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:responder_mobile/services/responder_location_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('firewatch/responder_location');

  tearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, null));

  test('navigation explains GPS services off and never returns a guessed point', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => {'error': 'services_off'});
    final location = ResponderLocationService();
    expect(await location.current(), isNull);
    expect(location.lastFailure, contains('Turn on device GPS'));
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => {'error': 'stale'});
    expect(await location.current(), isNull);
    expect(location.lastFailure, contains('old GPS fix'));
  });

  test('navigation accepts only a finite fresh fix from the device channel', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => {'latitude': 14.6, 'longitude': 120.98, 'accuracy': 20.0});
    final location = ResponderLocationService();
    final fix = await location.current();
    expect(fix?.point.latitude, 14.6);
    expect(fix?.accuracyMeters, 20);
    expect(location.lastFailure, isNull);
  });

  test('navigation automatically retries a temporary delayed first fix', () async {
    final location = ResponderLocationService();
    var requests = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async {
      requests++;
      if (requests == 1) return {'error': 'timeout'};
      if (requests == 2) return {'latitude': 14.6, 'longitude': 120.98, 'accuracy': 150.0};
      return {'latitude': 14.6, 'longitude': 120.98, 'accuracy': 20.0};
    });
    final fix = await location.acquireForNavigation(
      isActive: () => true,
      retryDelay: Duration.zero,
    );
    expect(fix?.point.latitude, 14.6);
    expect(requests, 3);
  });

  test('navigation stops after the bounded first-fix attempts', () async {
    final location = ResponderLocationService();
    var requests = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async {
      requests++;
      return {'error': 'stale'};
    });
    expect(await location.acquireForNavigation(
      isActive: () => true,
      retryDelay: Duration.zero,
    ), isNull);
    expect(requests, 3);
    expect(location.lastFailure, contains('old GPS fix'));
  });

  test('navigation reports denied permission or services off without retry', () async {
    for (final error in ['denied', 'services_off']) {
      final location = ResponderLocationService();
      var requests = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (_) async {
        requests++;
        return {'error': error};
      });
      expect(await location.acquireForNavigation(
        isActive: () => true,
        retryDelay: Duration.zero,
      ), isNull);
      expect(requests, 1);
      expect(location.lastFailure, contains(error == 'denied' ? 'permission denied' : 'services are off'));
    }
  });

  test('cancelled navigation ignores late fixes and does not retry', () async {
    final location = ResponderLocationService();
    final started = Completer<void>();
    final lateFix = Completer<Map<String, Object?>>();
    var active = true;
    var requests = 0;
    String? currentId;
    String? cancelledId;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'cancel') {
        cancelledId = call.arguments['requestId'] as String;
        return null;
      }
      requests++;
      currentId = call.arguments['requestId'] as String;
      started.complete();
      return lateFix.future;
    });
    final pending = location.acquireForNavigation(
      isActive: () => active,
      retryDelay: Duration.zero,
    );
    await started.future;
    active = false;
    await location.cancelCurrent();
    lateFix.complete({'latitude': 14.6, 'longitude': 120.98, 'accuracy': 20.0});
    expect(await pending, isNull);
    expect(requests, 1);
    expect(cancelledId, currentId);
  });
}
