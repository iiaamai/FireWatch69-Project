import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../models/incident_point.dart';

typedef IncidentMarkerData = ({IncidentPoint point, String severity, bool active, bool responder});

int incidentMarkerColor(String severity) => switch (severity) {
  'critical' => 0xFF991B1B,
  'high' => 0xFF9A3412,
  'medium' || 'moderate' => 0xFF95400E,
  'low' => 0xFF374151,
  _ => 0xFF9A3412,
};

final _markerImages = <int, Future<Uint8List>>{};

Future<Uint8List> responderMarkerImage() => _markerImages.putIfAbsent(0xFF0369A1, () async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(2);
  canvas.drawCircle(const Offset(19, 19), 17, Paint()..color = const Color(0xFF0369A1));
  final painter = TextPainter(text: const TextSpan(text: 'R', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)), textDirection: TextDirection.ltr)..layout();
  painter.paint(canvas, const Offset(12.5, 7));
  painter.dispose();
  final picture = recorder.endRecording();
  final image = await picture.toImage(76, 76);
  picture.dispose();
  try { final data = await image.toByteData(format: ui.ImageByteFormat.png); return data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes); }
  finally { image.dispose(); }
});

Future<Uint8List> incidentMarkerImage(int argb) =>
    _markerImages.putIfAbsent(argb, () async {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder)..scale(2);
      final color = Color(argb);
      void icon(IconData icon, double size, double x, double y) {
        final painter = TextPainter(
          text: TextSpan(
            text: String.fromCharCode(icon.codePoint),
            style: TextStyle(color: color, fontFamily: icon.fontFamily,
              package: icon.fontPackage, fontSize: size, height: 1),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        painter.paint(canvas, Offset(x, y));
        painter.dispose();
      }
      canvas.drawCircle(const Offset(19, 13), 9, Paint()..color = Colors.white);
      icon(Icons.location_on_outlined, 38, 0, -3);
      canvas.drawCircle(const Offset(19, 12.8), 4.7, Paint()..color = Colors.white);
      icon(Icons.local_fire_department, 13, 12.5, 6.2);
      final picture = recorder.endRecording();
      final image = await picture.toImage(76, 64);
      picture.dispose();
      try {
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        return data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      } finally {
        image.dispose();
      }
    });
