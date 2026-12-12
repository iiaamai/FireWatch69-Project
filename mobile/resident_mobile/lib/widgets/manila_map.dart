import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';

import '../constants.dart';
import '../fw_screen.dart';
import '../models/incident_point.dart';

const _buildToken = String.fromEnvironment('MAPBOX_ACCESS_TOKEN');

String get _mapboxToken {
  if (_buildToken.trim().isNotEmpty) return _buildToken.trim();
  return dotenv.isInitialized
      ? (dotenv.env['MAPBOX_ACCESS_TOKEN'] ?? '').trim()
      : '';
}

bool get hasMapboxPublicToken => _mapboxToken.startsWith('pk.');

void configureMapbox() {
  if (hasMapboxPublicToken) MapboxOptions.setAccessToken(_mapboxToken);
}

/// Manila is the opening camera position, not a service boundary.
class ManilaMap extends StatefulWidget {
  const ManilaMap({
    super.key,
    this.height,
    this.interactive = false,
    this.incidentPoints = const [],
    this.focus,
    this.onIncidentTap,
  });

  final double? height;
  final bool interactive;
  final List<IncidentPoint> incidentPoints;
  final IncidentPoint? focus;
  final ValueChanged<IncidentPoint>? onIncidentTap;

  @override
  State<ManilaMap> createState() => _ManilaMapState();
}

class _ManilaMapState extends State<ManilaMap> {
  CircleAnnotationManager? _manager;
  MapboxMap? _map;
  final _pointByAnnotation = <String, IncidentPoint>{};
  Cancelable? _tapEvents;
  Future<void> _updates = Future.value();
  int _revision = 0;

  Point _geo(IncidentPoint point) =>
      Point(coordinates: Position(point.longitude, point.latitude));

  Future<void> _onMapCreated(MapboxMap map) async {
    _map = map;
    try {
      final manager = await map.annotations.createCircleAnnotationManager();
      if (!mounted || _map != map) return;
      _manager = manager;
      _tapEvents?.cancel();
      _tapEvents = manager.tapEvents(
        onTap: (annotation) {
          final point = _pointByAnnotation[annotation.id];
          if (mounted &&
              point != null &&
              widget.incidentPoints.contains(point)) {
            widget.onIncidentTap?.call(point);
          }
        },
      );
      _syncPoints();
    } on Exception {
      // The platform view can close while its controller is initializing.
    }
  }

  void _syncPoints() {
    final manager = _manager;
    if (manager == null) return;
    final revision = ++_revision;
    final points = widget.incidentPoints.toSet().toList(growable: false);
    _updates = _updates.then((_) async {
      if (!mounted || revision != _revision) return;
      try {
        _pointByAnnotation.clear();
        await manager.deleteAll();
        if (!mounted || revision != _revision || points.isEmpty) return;
        final annotations = await manager.createMulti([
          for (final point in points)
            CircleAnnotationOptions(
              geometry: _geo(point),
              circleColor: 0xFFB91C1C,
              circleRadius: 8,
              circleStrokeColor: 0xFFFFFFFF,
              circleStrokeWidth: 2,
            ),
        ]);
        if (!mounted || revision != _revision) return;
        for (var i = 0; i < annotations.length && i < points.length; i++) {
          final annotation = annotations[i];
          if (annotation != null) _pointByAnnotation[annotation.id] = points[i];
        }
      } on Exception {
        // Native map may be tearing down when leaving the screen.
      }
    });
  }

  @override
  void dispose() {
    _tapEvents?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant ManilaMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.incidentPoints, widget.incidentPoints)) {
      _syncPoints();
    }
    final focus = widget.focus;
    final map = _map;
    if (focus != null && focus != oldWidget.focus && map != null) {
      unawaited(_focusMap(map, focus));
    }
  }

  Future<void> _focusMap(MapboxMap map, IncidentPoint focus) async {
    try {
      await map.setCamera(CameraOptions(center: _geo(focus), zoom: 14));
    } on Exception {
      // A departing view no longer needs a camera update.
    }
  }

  @override
  Widget build(BuildContext context) {
    final supported =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);
    final Widget content;
    if (!hasMapboxPublicToken || !supported) {
      content = ColoredBox(
        color: Fw69Colors.neutralBg,
        child: Center(
          child: Text(
            !hasMapboxPublicToken
                ? 'Map unavailable: Mapbox access is not configured'
                : 'Map available on Android and iOS',
            textAlign: TextAlign.center,
          ),
        ),
      );
    } else {
      final focus = widget.focus;
      content = MapWidget(
        onMapCreated: _onMapCreated,
        viewport: CameraViewportState(
          center: _geo(focus ?? (longitude: 120.9865, latitude: 14.59)),
          zoom: focus == null ? 11.8 : 14,
          bearing: 0,
          pitch: 0,
        ),
        styleUri: MapboxStyles.MAPBOX_STREETS,
      );
    }

    final map = IgnorePointer(ignoring: !widget.interactive, child: content);
    final height = widget.height;
    return height == null
        ? map
        : SizedBox(
            height: height.h,
            width: double.infinity,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12.r),
              child: map,
            ),
          );
  }
}
