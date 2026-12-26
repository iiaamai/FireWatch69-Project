import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../models/incident_point.dart';

typedef IncidentMarkerData = ({
  IncidentPoint point,
  String severity,
  bool active,
  bool responder,
});

int incidentMarkerColor(String severity) => switch (severity) {
  'critical' => 0xFF991B1B,
  'high' => 0xFF9A3412,
  'medium' || 'moderate' => 0xFF95400E,
  'low' => 0xFF374151,
  _ => 0xFF9A3412,
};

final _markerImages = <int, Future<Uint8List>>{};

Future<Uint8List> responderMarkerImage() =>
    _markerImages.putIfAbsent(0xFF0369A1, () async {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder)..scale(2);
      canvas.drawCircle(
        const Offset(18, 18),
        16,
        Paint()..color = const Color(0xFF0369A1),
      );
      final painter = TextPainter(
        text: const TextSpan(
          text: 'R',
          style: TextStyle(
            color: Colors.white,
            fontSize: 21,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(canvas, const Offset(11.5, 6));
      painter.dispose();
      final picture = recorder.endRecording();
      final image = await picture.toImage(72, 72);
      picture.dispose();
      try {
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        return data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
      } finally {
        image.dispose();
      }
    });

Future<Uint8List> incidentMarkerImage(int argb) => _markerImages.putIfAbsent(
  argb,
  () async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(2);
    final color = Color(argb);
    final pin = Path()
      ..moveTo(18, 32)
      ..cubicTo(14, 26, 5, 19, 5, 13)
      ..cubicTo(5, 5, 10.5, 1, 18, 1)
      ..cubicTo(25.5, 1, 31, 5, 31, 13)
      ..cubicTo(31, 19, 22, 26, 18, 32)
      ..close();
    canvas.drawPath(pin, Paint()..color = Colors.white);
    canvas.drawPath(
      pin,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeJoin = StrokeJoin.round,
    );
    final flame = Path()
      ..moveTo(18, 23)
      ..cubicTo(12, 23, 11, 19, 13, 16)
      ..cubicTo(14, 14, 16, 12, 16, 8)
      ..cubicTo(20, 11, 19, 14, 19, 16)
      ..cubicTo(21, 15, 22, 13, 22, 11)
      ..cubicTo(27, 17, 25, 23, 18, 23)
      ..close();
    canvas.drawPath(flame, Paint()..color = color);
    canvas.drawCircle(const Offset(18, 19), 1.8, Paint()..color = Colors.white);
    final picture = recorder.endRecording();
    final image = await picture.toImage(72, 68);
    picture.dispose();
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } finally {
      image.dispose();
    }
  },
);
