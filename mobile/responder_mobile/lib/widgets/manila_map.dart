import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';

import '../constants.dart';
import '../config/map_bounds.dart';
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
    this.routePoints = const [],
    this.compassBottomInset,
    this.driving = false,
    this.drivingLocationAvailable = false,
    this.drivingPosition,
    this.travelBearing,
  });

  final double? height;
  final bool interactive;
  final List<IncidentMarkerData> incidentMarkers;
  final IncidentPoint? focus;
  final List<IncidentPoint> routePoints;
  final double? compassBottomInset;
  final bool driving;
  final bool drivingLocationAvailable;
  final IncidentPoint? drivingPosition;
  final double? travelBearing;

  @override
  ManilaMapState createState() => ManilaMapState();
}

class ManilaMapState extends State<ManilaMap> {
  PointAnnotationManager? _manager;
  PolylineAnnotationManager? _routeManager;
  CircleAnnotationManager? _rings;
  Timer? _pulseTimer;
  bool _reduceMotion = false;
  bool _syncing = false;
  bool _paintingPulse = false;
  MapboxMap? _map;
  Future<void> _updates = Future.value();
  int _revision = 0;
  final _bearing = ValueNotifier<double>(0);
  final _gestureSubscriptions = <StreamSubscription<MapContentGestureContext>>[];
  bool _following = true;
  PointAnnotationManager? _drivingMarkerManager;
  PointAnnotation? _drivingMarker;
  PolylineAnnotation? _routeLine;
  bool _drivingUpdateBusy = false;
  bool _drivingUpdatePending = false;
  Future<void> _routeUpdates = Future.value();
  int _routeRevision = 0;

  void _pauseFollowing() {
    if (!mounted || !_following) return;
    setState(() => _following = false);
  }

  void _resumeFollowing() {
    if (!widget.drivingLocationAvailable) return;
    setState(() => _following = true);
    unawaited(_syncDrivingLocation());
  }

  Future<void> _syncDrivingLocation() async {
    final map = _map;
    if (map == null || !widget.driving) return;
    final manager = _drivingMarkerManager;
    if (manager == null) return;
    _drivingUpdatePending = true;
    if (_drivingUpdateBusy) return;
    _drivingUpdateBusy = true;
    try {
      while (_drivingUpdatePending && mounted && _map == map) {
        _drivingUpdatePending = false;
        final position = widget.drivingLocationAvailable ? widget.drivingPosition : null;
        if (position == null) {
          final marker = _drivingMarker;
          if (marker != null) {
            await manager.delete(marker);
            _drivingMarker = null;
          }
          continue;
        }
        final point = _geo(position);
        final marker = _drivingMarker;
        if (marker == null) {
          _drivingMarker = await manager.create(PointAnnotationOptions(
            geometry: point, image: await responderMarkerImage(), iconAnchor: IconAnchor.BOTTOM,
          ));
        } else {
          marker.geometry = point;
          await manager.update(marker);
        }
        if (mounted && _map == map && _following && widget.drivingLocationAvailable &&
            position == widget.drivingPosition) {
          await map.setCamera(CameraOptions(center: point, zoom: 17, pitch: 50,
            bearing: widget.travelBearing ?? 0,
            padding: MbxEdgeInsets(top: 125, left: 20, right: 20, bottom: 225)));
        }
      }
    } on Exception {
      // The map may be closing or OS location permission may have changed.
    } finally {
      _drivingUpdateBusy = false;
    }
  }

  Future<void> _resetNorth() async {
    _pauseFollowing();
    try {
      await _map?.setCamera(CameraOptions(bearing: 0));
    } on Exception {
      // A disappearing map no longer needs to rotate.
    }
  }

  Point _geo(IncidentPoint point) =>
      Point(coordinates: Position(point.longitude, point.latitude));

  Future<void> focusPoint(IncidentPoint point) async {
    final map = _map;
    if (map == null) return;
    try {
      await map.setCamera(CameraOptions(center: _geo(point), zoom: 15));
    } on Exception {
      // The native map can be disposing while the user leaves the screen.
    }
  }

  Future<void> _onMapCreated(MapboxMap map) async {
    _map = map;
    await map.compass.updateSettings(CompassSettings(
      // The driving compass explicitly exits heading follow before resetting
      // north. Other maps retain their existing native compass.
      enabled: !widget.driving,
      position: OrnamentPosition.BOTTOM_RIGHT,
      marginRight: 16,
      marginBottom: widget.compassBottomInset ?? (widget.height == null ? 96 : 16),
      clickable: true,
      fadeWhenFacingNorth: false,
    ));
    try {
      final bounds = configuredMapBounds;
      if (bounds != null) {
        await map.setBounds(CameraBoundsOptions(bounds: CoordinateBounds(
          southwest: _geo(bounds.southwest),
          northeast: _geo(bounds.northeast),
          infiniteBounds: false,
        )));
      }
      final rings = await map.annotations.createCircleAnnotationManager();
      final manager = await map.annotations.createPointAnnotationManager();
      final routeManager = await map.annotations.createPolylineAnnotationManager();
      await manager.setIconAllowOverlap(true);
      await manager.setIconIgnorePlacement(true);
      if (!mounted || _map != map) return;
      _manager = manager;
      _routeManager = routeManager;
      _rings = rings;
      _syncPoints();
      _syncRoute();
      if (widget.driving) {
        _drivingMarkerManager = await map.annotations.createPointAnnotationManager();
        await _drivingMarkerManager?.setIconAllowOverlap(true);
        if (!mounted || _map != map) return;
        for (final subscription in _gestureSubscriptions) {
          unawaited(subscription.cancel());
        }
        _gestureSubscriptions.clear();
        for (final stream in [
          map.gestures.pan.gestureEvents,
          map.gestures.zoom.gestureEvents,
          map.gestures.rotate.gestureEvents,
          map.gestures.pitch.gestureEvents,
        ]) {
          _gestureSubscriptions.add(stream.listen((event) {
            if (event.gestureState == GestureState.started) _pauseFollowing();
          }));
        }
        unawaited(_syncDrivingLocation());
      }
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
          options.add(PointAnnotationOptions(
            geometry: _geo(marker.point),
            image: marker.responder ? await responderMarkerImage() : await incidentMarkerImage(incidentMarkerColor(marker.severity)),
            iconAnchor: IconAnchor.BOTTOM,
            iconSize: 1.2,
          ));
        }
        if (!mounted || revision != _revision) return;
        await manager.createMulti(options);
        if (mounted && revision == _revision && active.isNotEmpty && !_reduceMotion) {
          _startPulse();
        }
      } on Exception {
        // Native map may be tearing down when leaving the screen.
      } finally {
        _syncing = false;
      }
    });
  }

  void _syncRoute() {
    final manager = _routeManager;
    if (manager == null) return;
    final points = List<IncidentPoint>.of(widget.routePoints);
    final revision = ++_routeRevision;
    _routeUpdates = _routeUpdates.then((_) async {
      if (!mounted || revision != _routeRevision) return;
      try {
        final old = _routeLine;
        if (points.length < 2) {
          if (old != null) await manager.delete(old);
          _routeLine = null;
          return;
        }
        final geometry = LineString(coordinates: points.map((point) => Position(point.longitude, point.latitude)).toList());
        if (old == null) {
          _routeLine = await manager.create(PolylineAnnotationOptions(
            geometry: geometry, lineColor: 0xFF0369A1, lineWidth: 6, lineOpacity: 0.9,
          ));
        } else {
          old.geometry = geometry;
          await manager.update(old);
        }
        final map = _map;
        if (map != null && widget.interactive && !widget.driving) {
          final camera = await map.cameraForCoordinates(
            [_geo(points.first), _geo(points.last)],
            MbxEdgeInsets(top: 110, left: 28, bottom: 280, right: 28),
            0,
            0,
          );
          if (mounted) await map.setCamera(camera);
        }
      } on Exception {
        // The map may have closed while route annotations were updating.
      }
    });
  }

  void _startPulse() {
    _pulseTimer?.cancel();
    _pulseTimer = Timer.periodic(const Duration(milliseconds: 100), (timer) async {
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
    for (final subscription in _gestureSubscriptions) {
      unawaited(subscription.cancel());
    }
    _bearing.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant ManilaMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!listEquals(oldWidget.incidentMarkers, widget.incidentMarkers)) {
      _syncPoints();
    }
    if (!listEquals(oldWidget.routePoints, widget.routePoints)) _syncRoute();
    final focus = widget.focus;
    final map = _map;
    if (widget.driving &&
        (widget.drivingLocationAvailable != oldWidget.drivingLocationAvailable ||
         widget.drivingPosition != oldWidget.drivingPosition ||
         widget.travelBearing != oldWidget.travelBearing)) {
      unawaited(_syncDrivingLocation());
    }
    if (!widget.driving && focus != null && focus != oldWidget.focus && map != null) {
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
      final bounds = configuredMapBounds;
      final defaultPoint = bounds == null
          ? (longitude: 120.9865, latitude: 14.59)
          : (longitude: (bounds.southwest.longitude + bounds.northeast.longitude) / 2,
             latitude: (bounds.southwest.latitude + bounds.northeast.latitude) / 2);
      final platformMap = MapAvailability(builder: (loaded, failed) => IgnorePointer(ignoring: !widget.interactive, child: MapWidget(
        onMapLoadedListener: (_) => loaded(),
        onMapLoadErrorListener: (event) {
          if (event.type == MapLoadErrorType.STYLE) failed();
        },
        onMapCreated: _onMapCreated,
        onCameraChangeListener: widget.driving ? (event) {
          if (mounted) _bearing.value = event.cameraState.bearing;
        } : null,
        viewport: CameraViewportState(
          center: _geo(focus ?? defaultPoint),
          zoom: focus == null ? 11.8 : 14,
          bearing: 0,
          pitch: 0,
        ),
        styleUri: MapboxStyles.MAPBOX_STREETS,
      )));
      content = widget.driving ? Stack(
        fit: StackFit.expand,
        children: [
          platformMap,
          Positioned(
            right: 16,
            bottom: widget.compassBottomInset ?? 96,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!_following && widget.drivingLocationAvailable) ...[
                  Material(
                    shape: const CircleBorder(),
                    color: Fw69Colors.neutralSurface,
                    elevation: 2,
                    child: IconButton(
                      tooltip: 'Resume following my location',
                      onPressed: _resumeFollowing,
                      icon: const Icon(Icons.my_location),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                Material(
                  shape: const CircleBorder(),
                  color: Fw69Colors.neutralSurface,
                  elevation: 2,
                  child: IconButton(
                    tooltip: 'Reset north',
                    onPressed: _resetNorth,
                    icon: ValueListenableBuilder<double>(
                      valueListenable: _bearing,
                      builder: (_, bearing, _) => Transform.rotate(
                        angle: -bearing * math.pi / 180,
                        child: const Icon(Icons.navigation, color: Fw69Colors.primary),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ) : platformMap;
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
