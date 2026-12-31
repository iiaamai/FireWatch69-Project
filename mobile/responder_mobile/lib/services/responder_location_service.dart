import 'package:flutter/services.dart';

import '../models/incident_point.dart';

class ResponderLocationService {
  static const _channel = MethodChannel('firewatch/responder_location');

  Future<bool> permissionDenied() async {
    try {
      return await _channel.invokeMethod<String>('permissionStatus') == 'denied';
    } on Exception {
      return false;
    }
  }

  Future<({IncidentPoint point, double accuracyMeters})?> current() async {
    try {
      final result = await _channel.invokeMapMethod<String, Object?>('current').timeout(const Duration(seconds: 15));
      final point = incidentPointFromLocation({'type': 'Point', 'coordinates': [result?['longitude'], result?['latitude']]});
      final accuracy = result?['accuracy'];
      if (point == null || accuracy is! num || !accuracy.isFinite || accuracy < 0) return null;
      return (point: point, accuracyMeters: accuracy.toDouble());
    } on Exception {
      return null;
    }
  }
}
