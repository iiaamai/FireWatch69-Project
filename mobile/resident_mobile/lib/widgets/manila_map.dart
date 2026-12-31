import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';

import '../constants.dart';
import '../fw_screen.dart';
import '../models/incident_point.dart';
import 'incident_marker.dart';
import 'map_availability.dart';

export 'incident_marker.dart' show IncidentMarkerData;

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
    this.incidentMarkers = const [],
    this.focus,
    this.onIncidentTap,
    this.onLocationPick,
  });

  final double? height;
  final bool interactive;
  final List<IncidentMarkerData> incidentMarkers;
  final IncidentPoint? focus;
  final ValueChanged<IncidentPoint>? onIncidentTap;
  final ValueChanged<IncidentPoint>? onLocationPick;

  @override
  State<ManilaMap> createState() => _ManilaMapState();
}

class _ManilaMapState extends State<ManilaMap> {
  PointAnnotationManager? _manager;
  CircleAnnotationManager? _rings;
  Timer? _pulseTimer;
  bool _reduceMotion = false;
  bool _syncing = false;
  bool _paintingPulse = false;
  MapboxMap? _map;
  final _pointByAnnotation = <String, IncidentPoint>{};
  Cancelable? _tapEvents;
  Future<void> _updates = Future.value();
  int _revision = 0;

  Point _geo(IncidentPoint point) =>
      Point(coordinates: Position(point.longitude, point.latitude));

  Future<void> _onMapCreated(MapboxMap map) async {
    _map = map;
    await map.compass.updateSettings(CompassSettings(
      position: OrnamentPosition.BOTTOM_RIGHT,
      marginRight: 16,
      marginBottom: widget.height == null ? 96 : 16,
      clickable: true,
      fadeWhenFacingNorth: false,
    ));
    if (widget.onLocationPick != null) {
      map.addInteraction(
        TapInteraction.onMap((event) {
          final position = event.point.coordinates;
          widget.onLocationPick?.call((
            longitude: position.lng.toDouble(),
            latitude: position.lat.toDouble(),
          ));
        }),
      );
      map.addInteraction(
        LongTapInteraction.onMap((event) {
          final position = event.point.coordinates;
          widget.onLocationPick?.call((
            longitude: position.lng.toDouble(),
            latitude: position.lat.toDouble(),
          ));
        }),
      );
    }
    try {
      final rings = await map.annotations.createCircleAnnotationManager();
      final manager = await map.annotations.createPointAnnotationManager();
      await manager.setIconAllowOverlap(true);
      await manager.setIconIgnorePlacement(true);
      if (!mounted || _map != map) return;
      _manager = manager;
      _rings = rings;
      _tapEvents?.cancel();
      _tapEvents = manager.tapEvents(
        onTap: (annotation) {
          final point = _pointByAnnotation[annotation.id];
          if (mounted &&
              point != null &&
              widget.incidentMarkers.any((marker) => marker.point == point)) {
            if (widget.onLocationPick != null) {
              widget.onLocationPick?.call(point);
            } else {
              widget.onIncidentTap?.call(point);
            }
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
    final points = widget.incidentMarkers.toSet().toList(growable: false);
    _updates = _updates.then((_) async {
      if (!mounted || revision != _revision) return;
      _syncing = true;
      _pulseTimer?.cancel();
      try {
        _pointByAnnotation.clear();
        await manager.deleteAll();
        await _rings?.deleteAll();
        if (!mounted || revision != _revision || points.isEmpty) return;
        final active = points.where((marker) => marker.active);
        if (active.isNotEmpty) {
          await _rings?.setCircleRadius(16);
          await _rings?.setCircleStrokeOpacity(0.45);
          await _rings?.createMulti([
            for (final marker in active)
              CircleAnnotationOptions(
                geometry: _geo(marker.point),
                circleOpacity: 0,
                circleStrokeColor: incidentMarkerColor(marker.severity),
                circleStrokeWidth: 2,
              ),
          ]);
        }
        final options = <PointAnnotationOptions>[];
        for (final marker in points) {
          options.add(
            PointAnnotationOptions(
              geometry: _geo(marker.point),
              image: marker.responder
                  ? await responderMarkerImage()
                  : await incidentMarkerImage(
                      incidentMarkerColor(marker.severity),
                    ),
              iconAnchor: IconAnchor.BOTTOM,
              iconSize: 1.2,
            ),
          );
        }
        if (!mounted || revision != _revision) return;
        final annotations = await manager.createMulti(options);
        if (mounted &&
            revision == _revision &&
            active.isNotEmpty &&
            !_reduceMotion) {
          _startPulse();
        }
        if (!mounted || revision != _revision) return;
        for (var i = 0; i < annotations.length && i < points.length; i++) {
          final annotation = annotations[i];
          if (annotation != null) {
            _pointByAnnotation[annotation.id] = points[i].point;
          }
        }
      } on Exception {
        // Native map may be tearing down when leaving the screen.
      } finally {
        _syncing = false;
      }
    });
  }

  void _startPulse() {
    _pulseTimer?.cancel();
    _pulseTimer = Timer.periodic(const Duration(milliseconds: 100), (
      timer,
    ) async {
      final rings = _rings;
      if (!mounted || rings == null || _syncing || _paintingPulse) return;
      final phase = (timer.tick % 18) / 18;
      _paintingPulse = true;
      try {
        await rings.setCircleRadius(12 + 17 * phase);
        if (mounted && timer.isActive) {
          await rings.setCircleStrokeOpacity(0.65 * (1 - phase));
        }
      } on Exception {
        timer.cancel();
      } finally {
        _paintingPulse = false;
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (_reduceMotion != reduced) {
      _reduceMotion = reduced;
      _pulseTimer?.cancel();
      _syncPoints();
    }
  }

  @override
  void dispose() {
    _pulseTimer?.cancel();
    _tapEvents?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant ManilaMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.incidentMarkers, widget.incidentMarkers)) {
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
      const defaultPoint = (longitude: 120.9865, latitude: 14.59);
      content = MapAvailability(
        builder: (loaded, failed) => IgnorePointer(
          ignoring: !widget.interactive,
          child: MapWidget(
            onMapLoadedListener: (_) => loaded(),
            onMapLoadErrorListener: (event) {
              if (event.type == MapLoadErrorType.STYLE) failed();
            },
            onMapCreated: _onMapCreated,
            viewport: CameraViewportState(
              center: _geo(focus ?? defaultPoint),
              zoom: focus == null ? 11.8 : 14,
              bearing: 0,
              pitch: 0,
            ),
            styleUri: MapboxStyles.MAPBOX_STREETS,
          ),
        ),
      );
    }

    final map = content;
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
