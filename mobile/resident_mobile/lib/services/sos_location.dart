import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../models/incident_point.dart';

const _location = MethodChannel('firewatch/sos_location');

typedef SosFix = ({IncidentPoint point, double accuracyMeters});

Future<SosFix?> currentSosLocation() async {
  if (kIsWeb) return null;
  try {
    if (defaultTargetPlatform == TargetPlatform.android) {
      final status = await Permission.locationWhenInUse.request();
      if (!status.isGranted) return null;
    } else if (defaultTargetPlatform != TargetPlatform.iOS) {
      return null;
    }
    final result = await _location
        .invokeMapMethod<String, Object?>('current')
        .timeout(const Duration(seconds: 15));
    final point = incidentPointFromLocation({
      'type': 'Point',
      'coordinates': [result?['longitude'], result?['latitude']],
    });
    final accuracy = result?['accuracy'];
    if (point == null || accuracy is! num || !accuracy.isFinite || accuracy < 0) {
      return null;
    }
    return (point: point, accuracyMeters: accuracy.toDouble());
  } on Exception {
    return null;
  }
}
