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
    this.fitTrackingPoints = false,
    this.incidentMarkers = const [],
    this.responderPoints = const {},
    this.responderRoutes = const {},
    this.onResponderRendered,
    this.focus,
    this.onIncidentTap,
    this.onLocationPick,
  });

  final double? height;
  final bool interactive;
  final bool fitTrackingPoints;
  final List<IncidentMarkerData> incidentMarkers;
  final Map<String, IncidentPoint> responderPoints;
  final Map<String, List<IncidentPoint>> responderRoutes;
  final ValueChanged<String>? onResponderRendered;
  final IncidentPoint? focus;
  final ValueChanged<IncidentPoint>? onIncidentTap;
  final ValueChanged<IncidentPoint>? onLocationPick;

  @override
  State<ManilaMap> createState() => _ManilaMapState();
}

class _ManilaMapState extends State<ManilaMap> {
  PointAnnotationManager? _manager;
  CircleAnnotationManager? _rings;
  PointAnnotationManager? _responders;
  PolylineAnnotationManager? _routes;
  final _responderAnnotations = <String, PointAnnotation>{};
  final _routeAnnotations = <String, PolylineAnnotation>{};
  final _renderedRoutes = <String, List<IncidentPoint>>{};
  int _trackingRevision = 0;
  Future<void> _trackingUpdates = Future.value();
  bool _fitWithResponders = false;
  Timer? _pulseTimer;
  bool _reduceMotion = false;
  bool _syncing = false;
  bool _paintingPulse = false;
  MapboxMap? _map;
  final _pointByAnnotation = <String, IncidentPoint>{};
  Cancelable? _tapEvents;
  Future<void> _updates = Future.value();
  int _revision = 0;
  int _cameraRevision = 0;
  bool _autoFit = true;
  final _gestureSubscriptions = <StreamSubscription<MapContentGestureContext>>[];

  void _pauseFit() {
    if (!mounted || !_autoFit) return;
    _cameraRevision++;
    setState(() => _autoFit = false);
  }

  Future<void> _fitTracking() async {
    final map = _map;
    if (!widget.fitTrackingPoints || !_autoFit || map == null) return;
    final revision = ++_cameraRevision;
    final points = {...widget.incidentMarkers.map((marker) => marker.point), ...widget.responderPoints.values}.toList();
    if (points.isEmpty) return;
    try {
      final camera = points.length == 1
          ? CameraOptions(center: _geo(points.first), zoom: 14)
          : await map.cameraForCoordinates(
              points.map(_geo).toList(),
              MbxEdgeInsets(top: 210, left: 40, bottom: 260, right: 40),
              0, 0,
            );
      if (mounted && map == _map && revision == _cameraRevision && _autoFit) {
        await map.setCamera(camera);
      }
    } on Exception {
      // Platform view may close while calculating bounds.
    }
  }


  Point _geo(IncidentPoint point) =>
      Point(coordinates: Position(point.longitude, point.latitude));

  Future<void> _onMapCreated(MapboxMap map) async {
    _map = map;
    if (widget.fitTrackingPoints) {
      for (final stream in [map.gestures.pan.gestureEvents, map.gestures.zoom.gestureEvents, map.gestures.rotate.gestureEvents, map.gestures.pitch.gestureEvents]) {
        _gestureSubscriptions.add(stream.listen((event) {
          if (event.gestureState == GestureState.started) _pauseFit();
        }));
      }
      unawaited(_fitTracking());
    }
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
      if (widget.fitTrackingPoints) {
        _routes = await map.annotations.createPolylineAnnotationManager();
        _responders = await map.annotations.createPointAnnotationManager();
        await _responders?.setIconAllowOverlap(true);
        await _responders?.setIconIgnorePlacement(true);
        if (!mounted || _map != map) return;
        _syncResponders();
      }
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

  void _syncResponders() {
    final markers = _responders;
    final routes = _routes;
    if (markers == null || routes == null) return;
    final revision = ++_trackingRevision;
    _trackingUpdates = _trackingUpdates.then((_) async {
      if (!mounted || revision != _trackingRevision) return;
      final points = widget.responderPoints;
      final lines = widget.responderRoutes;
      try {
        for (final entry in _responderAnnotations.entries.toList()) {
          if (points.containsKey(entry.key)) continue;
          await markers.delete(entry.value);
          _responderAnnotations.remove(entry.key);
        }
        for (final entry in points.entries) {
          if (!mounted || revision != _trackingRevision) return;
          final annotation = _responderAnnotations[entry.key];
          final point = _geo(entry.value);
          if (annotation == null) {
            _responderAnnotations[entry.key] = await markers.create(PointAnnotationOptions(
              geometry: point, image: await responderMarkerImage(),
              iconAnchor: IconAnchor.BOTTOM, iconSize: 1.2,
            ));
            widget.onResponderRendered?.call(entry.key);
          } else if (annotation.geometry.coordinates != point.coordinates) {
            if (!_reduceMotion) {
              final start = annotation.geometry.coordinates;
              final end = point.coordinates;
              annotation.geometry = Point(coordinates: Position(
                (start.lng + end.lng) / 2, (start.lat + end.lat) / 2,
              ));
              await markers.update(annotation);
              await Future<void>.delayed(const Duration(milliseconds: 100));
              if (!mounted || revision != _trackingRevision) return;
            }
            annotation.geometry = point;
            await markers.update(annotation);
            widget.onResponderRendered?.call(entry.key);
          }
        }
        for (final entry in _routeAnnotations.entries.toList()) {
          if (lines.containsKey(entry.key)) continue;
          await routes.delete(entry.value);
          _routeAnnotations.remove(entry.key);
          _renderedRoutes.remove(entry.key);
        }
        for (final entry in lines.entries) {
          if (!mounted || revision != _trackingRevision) return;
          if (listEquals(_renderedRoutes[entry.key], entry.value)) continue;
          final geometry = LineString(coordinates: [
            for (final point in entry.value) Position(point.longitude, point.latitude),
          ]);
          final annotation = _routeAnnotations[entry.key];
          if (annotation == null) {
            _routeAnnotations[entry.key] = await routes.create(PolylineAnnotationOptions(
              geometry: geometry, lineColor: 0xFF0369A1, lineWidth: 4,
            ));
          } else {
            annotation.geometry = geometry;
            await routes.update(annotation);
          }
          _renderedRoutes[entry.key] = entry.value;
        }
      } on Exception {
        // The native map can close while annotations are updating.
      }
      if (!_fitWithResponders && points.isNotEmpty && mounted && revision == _trackingRevision) {
        _fitWithResponders = true;
        unawaited(_fitTracking());
      }
    });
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
    _cameraRevision++;
    for (final subscription in _gestureSubscriptions) {
      unawaited(subscription.cancel());
    }
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant ManilaMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!mapEquals(oldWidget.responderPoints, widget.responderPoints) ||
        !mapEquals(oldWidget.responderRoutes, widget.responderRoutes)) {
      _syncResponders();
    }
    if (!listEquals(oldWidget.incidentMarkers, widget.incidentMarkers)) {
      _syncPoints();
      if (widget.fitTrackingPoints) unawaited(_fitTracking());
    }
    final focus = widget.focus;
    final map = _map;
    if (!widget.fitTrackingPoints && focus != null && focus != oldWidget.focus && map != null) {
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
            onMapLoadedListener: (_) {
              loaded();
              if (widget.fitTrackingPoints) unawaited(_fitTracking());
            },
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

    final map = widget.fitTrackingPoints && hasMapboxPublicToken && supported
        ? Stack(fit: StackFit.expand, children: [
            content,
            Positioned(
              top: 224, right: 16,
              child: FloatingActionButton.small(
                heroTag: null,
                tooltip: 'Show incident and responders',
                onPressed: () {
                  setState(() => _autoFit = true);
                  unawaited(_fitTracking());
                },
                child: Icon(_autoFit ? Icons.gps_fixed : Icons.gps_not_fixed),
              ),
            ),
          ])
        : content;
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
