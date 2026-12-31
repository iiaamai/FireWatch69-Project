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
}
