import 'package:flutter/services.dart';

import '../models/incident_point.dart';

typedef ResponderFix = ({IncidentPoint point, double accuracyMeters});
typedef CapturedResponderFix = ({ResponderFix fix, DateTime capturedAt});
typedef FixMotion = ({int order, int ageAtArrival, int received, double? speed, double? course});

class ResponderLocationService {
  static const _channel = MethodChannel('firewatch/responder_location');
  static const _events = EventChannel('firewatch/responder_fixes');
  DateTime? lastCapturedAt;
  static int _nextRequest = 0;
  String? lastFailure;
  String? _failureCode;
  String? _activeRequest;
  final _clock = Stopwatch()..start();
  final _motion = <DateTime, FixMotion>{};

  FixMotion? motion(DateTime capturedAt) => _motion[capturedAt];
  int? ageMs(DateTime capturedAt) {
    final value = motion(capturedAt);
    return value == null ? null : value.ageAtArrival + _clock.elapsedMilliseconds - value.received;
  }

  void _recordMotion(Map event, DateTime capturedAt) {
    final order = event['elapsedMs'];
    final age = event['ageMs'];
    if (order is! int || age is! int) return;
    if (_motion.length >= 32) _motion.remove(_motion.keys.first);
    _motion[capturedAt] = (order: order, ageAtArrival: age, received: _clock.elapsedMilliseconds,
      speed: (event['speedMps'] as num?)?.toDouble(), course: (event['courseDegrees'] as num?)?.toDouble());
  }

  Stream<CapturedResponderFix> fixes() => _events.receiveBroadcastStream().map((event) {
    if (event is! Map || event['capturedAtMs'] is! int) return null;
    final point = incidentPointFromLocation({
      'type': 'Point',
      'coordinates': [event['longitude'], event['latitude']],
    });
    final accuracy = event['accuracy'];
    if (point == null || accuracy is! num || !accuracy.isFinite || accuracy < 0 || accuracy > 100) return null;
    final captured = DateTime.fromMillisecondsSinceEpoch(event['capturedAtMs'] as int, isUtc: true);
    _recordMotion(event, captured);
    return (
      fix: (point: point, accuracyMeters: accuracy.toDouble()),
      capturedAt: captured,
    );
  }).where((fix) => fix != null).cast<CapturedResponderFix>();

  Future<bool> permissionDenied() async {
    try {
      return await _channel.invokeMethod<String>('permissionStatus') == 'denied';
    } on Exception {
      return false;
    }
  }

  /// Cancel just this caller's native request; tracking may be using GPS too.
  Future<void> cancelCurrent() async {
    final id = _activeRequest;
    if (id == null) return;
    _activeRequest = null;
    try {
      await _channel.invokeMethod<void>('cancel', {'requestId': id});
    } on Exception {
      // A closed platform view cannot accept the cancellation message.
    }
  }

  Future<ResponderFix?> current() async {
    if (_activeRequest != null) return null;
    final id = '${++_nextRequest}';
    _activeRequest = id;
    lastCapturedAt = null;
    lastFailure = null;
    _failureCode = null;
    try {
      final result = await _channel.invokeMapMethod<String, Object?>(
        'current', {'requestId': id},
      ).timeout(const Duration(seconds: 15));
      if (_activeRequest != id) return null;
      _failureCode = result?['error'] as String?;
      lastFailure = switch (_failureCode) {
        'denied' => 'Location permission denied. Allow precise location in Android settings, then retry.',
        'services_off' => 'Location services are off. Turn on device GPS, then retry.',
        'timeout' => 'A fresh GPS fix was not found. Move to an open area and retry.',
        'stale' => 'Only an old GPS fix was available. Wait for a current fix, then retry.',
        'unavailable' => 'Device location is unavailable. Check GPS and retry.',
        'cancelled' => 'Location request was cancelled.',
        _ => null,
      };
      if (lastFailure != null) return null;
      final point = incidentPointFromLocation({
        'type': 'Point',
        'coordinates': [result?['longitude'], result?['latitude']],
      });
      final accuracy = result?['accuracy'];
      if (point == null || accuracy is! num || !accuracy.isFinite || accuracy < 0) {
        lastFailure = 'The GPS fix was invalid. Retry in an open area.';
        return null;
      }
      final capturedAt = result?['capturedAtMs'];
      if (capturedAt is int) {
        lastCapturedAt = DateTime.fromMillisecondsSinceEpoch(capturedAt, isUtc: true);
        _recordMotion(result!, lastCapturedAt!);
      }
      return (point: point, accuracyMeters: accuracy.toDouble());
    } on Exception {
      if (_activeRequest == id) {
        lastFailure = 'Location request timed out or failed. Check GPS and retry.';
        await cancelCurrent();
      }
      return null;
    } finally {
      if (_activeRequest == id) _activeRequest = null;
    }
  }

  /// Retry only temporary first-fix failures, sequentially. Permission/service
  /// failures require an explicit user action and must not silently retry.
  Future<ResponderFix?> acquireForNavigation({
    required bool Function() isActive,
    int maxAttempts = 3,
    Duration retryDelay = const Duration(milliseconds: 500),
  }) async {
    for (var attempt = 0; attempt < maxAttempts && isActive(); attempt++) {
      final fix = await current();
      if (!isActive()) return null;
      if (fix != null) {
        if (fix.accuracyMeters <= 100) return fix;
        lastFailure = 'GPS is too approximate for navigation. Move to an open area or retry.';
      }
      if (const {'denied', 'services_off', 'cancelled'}.contains(_failureCode)) {
        return null;
      }
      if (attempt + 1 < maxAttempts) {
        await Future<void>.delayed(retryDelay);
      }
    }
    return null;
  }
}
