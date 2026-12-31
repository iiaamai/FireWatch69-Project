import 'package:flutter/services.dart';

import '../models/incident_point.dart';

class ResponderLocationService {
  static const _channel = MethodChannel('firewatch/responder_location');
  String? lastFailure;

  Future<bool> permissionDenied() async {
    try {
      return await _channel.invokeMethod<String>('permissionStatus') == 'denied';
    } on Exception {
      return false;
    }
  }

  Future<({IncidentPoint point, double accuracyMeters})?> current() async {
    lastFailure = null;
    try {
      final result = await _channel.invokeMapMethod<String, Object?>('current').timeout(const Duration(seconds: 15));
      lastFailure = switch (result?['error']) {
        'denied' => 'Location permission denied. Allow precise location in Android settings, then retry.',
        'services_off' => 'Location services are off. Turn on device GPS, then retry.',
        'timeout' => 'A fresh GPS fix was not found. Move to an open area and retry.',
        'stale' => 'Only an old GPS fix was available. Wait for a current fix, then retry.',
        'unavailable' => 'Device location is unavailable. Check GPS and retry.',
        _ => null,
      };
      if (lastFailure != null) return null;
      final point = incidentPointFromLocation({'type': 'Point', 'coordinates': [result?['longitude'], result?['latitude']]});
      final accuracy = result?['accuracy'];
      if (point == null || accuracy is! num || !accuracy.isFinite || accuracy < 0) {
        lastFailure = 'The GPS fix was invalid. Retry in an open area.';
        return null;
      }
      return (point: point, accuracyMeters: accuracy.toDouble());
    } on Exception {
      lastFailure = 'Location request timed out or failed. Check GPS and retry.';
      return null;
    }
  }
}
