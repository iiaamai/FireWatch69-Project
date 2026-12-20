import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart' as mp;

import '../constants.dart';
import '../config/map_bounds.dart';
import '../models/incident_point.dart';
import '../services/sos_location.dart';
import 'manila_map.dart';
import 'incident_marker.dart';
import 'map_availability.dart';

typedef PickedLocation = ({IncidentPoint point, String address});

enum LocationPickerPin { location, fire }

class FireWatchLocationPicker extends StatefulWidget {
  const FireWatchLocationPicker({
    super.key,
    this.initialPoint,
    this.initialAddress = '',
    this.allowCoordinatesOnly = false,
    this.pin = LocationPickerPin.location,
  });

  final IncidentPoint? initialPoint;
  final String initialAddress;
  final bool allowCoordinatesOnly;
  final LocationPickerPin pin;

  static Future<PickedLocation?> open(
    BuildContext context, {
    IncidentPoint? point,
    String address = '',
    bool allowCoordinatesOnly = false,
    LocationPickerPin pin = LocationPickerPin.location,
  }) => Navigator.of(context).push<PickedLocation>(
    MaterialPageRoute(
      builder: (_) =>
          FireWatchLocationPicker(initialPoint: point, initialAddress: address, allowCoordinatesOnly: allowCoordinatesOnly, pin: pin),
    ),
  );

  @override
  State<FireWatchLocationPicker> createState() =>
      _FireWatchLocationPickerState();
}

class _FireWatchLocationPickerState extends State<FireWatchLocationPicker> {
  final _search = TextEditingController();
  final _http = http.Client();
  mp.MapboxMap? _map;
  IncidentPoint? _point;
  String _resolved = '';
  String? _error;
  bool _busy = false;
  bool _mapFailed = false;
  bool _findingLocation = false;
  bool _gpsInFlight = false;
  bool _moving = false;
  bool _selected = false;
  bool _approximate = false;
  bool _manualPan = false;
  final _pointers = <int>{};
  int _moveRequest = 0;
  int _gpsRequest = 0;
  bool _autoLocationStarted = false;
  bool _userMoved = false;
  Timer? _debounce;
  int _reverseRequest = 0;
  int _searchRequest = 0;
  List<({String name, IncidentPoint point})> _suggestions = [];

  String get _token => dotenv.maybeGet('MAPBOX_ACCESS_TOKEN')?.trim() ?? '';

  @override
  void initState() {
    super.initState();
    _point = widget.initialPoint;
    _selected = widget.initialPoint != null;
    _resolved = widget.initialAddress;
  }

  Widget _mapView(VoidCallback loaded, VoidCallback failed) => hasMapboxPublicToken
        ? mp.MapWidget(
            onMapLoadedListener: (_) {
              loaded();
              if (mounted && _mapFailed) setState(() => _mapFailed = false);
            },
            onMapLoadErrorListener: (event) {
              if (event.type == mp.MapLoadErrorType.STYLE) failed();
            },
            styleUri: mp.MapboxStyles.MAPBOX_STREETS,
            viewport: mp.CameraViewportState(
              center: mp.Point(coordinates: mp.Position(
                _point?.longitude ?? 120.9709,
                _point?.latitude ?? 14.6177,
              )),
              zoom: 15,
            ),
            onMapCreated: (map) {
              _map = map;
              if (_autoLocationStarted) return;
              _autoLocationStarted = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted && ModalRoute.of(context)?.isCurrent == true && _gpsRequest == 0) {
                  unawaited(_gps());
                }
              });
            },
            onCameraChangeListener: (_) {
              if (!mounted || !_userMoved) return;
              _reverseRequest++;
              setState(() { _moving = true; _busy = false; });
            },
            onMapIdleListener: (_) => _centerChanged(),
          )
        : const Center(child: Text('Mapbox access is not configured'));

  @override
  void dispose() {
    _debounce?.cancel();
    _reverseRequest++;
    _searchRequest++;
    _gpsRequest++;
    _search.dispose();
    _http.close();
    super.dispose();
  }

  Future<void> _move(IncidentPoint point, {bool approximate = false}) async {
    _cancelLocationRequest();
    final previousPoint = _point;
    final previousAddress = _resolved;
    final previousSelection = _selected;
    final previousApproximate = _approximate;
    if (_findingLocation) setState(() => _findingLocation = false);
    _debounce?.cancel();
    _reverseRequest++;
    _searchRequest++;
    _moveRequest++;
    final move = _moveRequest;
    setState(() {
      _point = point;
      _selected = true;
      _approximate = approximate;
      _manualPan = false;
      _moving = true;
      _resolved = '';
      _error = null;
      _suggestions = [];
    });
    final map = _map;
    if (map == null) {
      if (mounted && move == _moveRequest) {
        setState(() {
          _point = previousPoint; _resolved = previousAddress; _selected = previousSelection; _approximate = previousApproximate;
          _moving = false; _busy = false; _error = 'Map is still loading. Please try again.';
        });
      }
      return;
    }
    try {
      await map.flyTo(
        mp.CameraOptions(
          center: mp.Point(
            coordinates: mp.Position(point.longitude, point.latitude),
          ),
          zoom: 15,
        ),
        mp.MapAnimationOptions(duration: 500),
      );
    } catch (_) {
      if (mounted && move == _moveRequest) {
        setState(() {
          _point = previousPoint; _resolved = previousAddress; _selected = previousSelection; _approximate = previousApproximate;
          _moving = false; _busy = false; _error = 'Could not move the map. Please try again.';
        });
      }
    }
  }

  Future<void> _centerChanged() async {
    final map = _map;
    if (map == null) return;
    final request = ++_moveRequest;
    final center = (await map.getCameraState()).center.coordinates;
    if (!mounted || request != _moveRequest) return;
    final point = (
      longitude: center.lng.toDouble(),
      latitude: center.lat.toDouble(),
    );
    if (!_userMoved && !_moving) return;
    _reverseRequest++;
    setState(() {
      if (_approximate && _manualPan && point != _point) _approximate = false;
      _manualPan = false;
      if (_moving) _selected = true;
      _point = point;
      _moving = false;
      _userMoved = false;
      _resolved = '';
      _busy = true;
      _error = null;
    });
    unawaited(_reverse(point));
  }

  Future<void> _reverse(IncidentPoint point) async {
    if (_token.isEmpty) return;
    final request = ++_reverseRequest;
    setState(() => _busy = true);
    try {
      final uri = Uri.https(
        'api.mapbox.com',
        '/geocoding/v5/mapbox.places/${point.longitude},${point.latitude}.json',
        {'access_token': _token, 'limit': '1', 'types': 'address,poi,place'},
      );
      final response = await _http
          .get(uri)
          .timeout(const Duration(seconds: 10));
      if (!mounted || request != _reverseRequest) return;
      final features =
          (jsonDecode(response.body) as Map<String, dynamic>)['features']
              as List? ??
          [];
      setState(() {
        _resolved = features.isEmpty
            ? ''
            : (features.first['place_name'] as String? ?? '');
        _error = _resolved.isEmpty
            ? 'No address found here. Move the pin or search.'
            : null;
      });
    } catch (_) {
      if (mounted && request == _reverseRequest) {
        setState(() { _resolved = ''; _error = 'Address lookup failed. Selected coordinates can still be used for SOS.'; });
      }
    } finally {
      if (mounted && request == _reverseRequest) setState(() => _busy = false);
    }
  }

  Future<void> _suggest(String query) async {
    if (query.trim().length < 2 || _token.isEmpty) {
      setState(() => _suggestions = []);
      return;
    }
    final request = ++_searchRequest;
    try {
      final uri = Uri.https(
        'api.mapbox.com',
        '/geocoding/v5/mapbox.places/$query.json',
        {
          'access_token': _token,
          'limit': '5',
          'types': 'address,poi,place',
          'proximity': '120.9709,14.6177',
        },
      );
      final response = await _http
          .get(uri)
          .timeout(const Duration(seconds: 10));
      if (!mounted || request != _searchRequest) return;
      final features =
          (jsonDecode(response.body) as Map<String, dynamic>)['features']
              as List? ??
          [];
      setState(
        () => _suggestions = [
          for (final feature in features)
            if (feature['center'] is List &&
                (feature['center'] as List).length == 2)
              (
                name: feature['place_name'] as String? ?? '',
                point: (
                  longitude: (feature['center'][0] as num).toDouble(),
                  latitude: (feature['center'][1] as num).toDouble(),
                ),
              ),
        ],
      );
    } catch (_) {
      if (mounted && request == _searchRequest) setState(() => _suggestions = []);
    }
  }

  Future<void> _gps() async {
    if (_gpsInFlight) return;
    final request = ++_gpsRequest;
    setState(() { _gpsInFlight = true; _findingLocation = true; _error = null; });
    final SosFix? fix;
    try {
      fix = await currentSosLocation();
    } finally {
      if (mounted) setState(() { _gpsInFlight = false; _findingLocation = false; });
    }
    if (!mounted || !ModalRoute.of(context)!.isCurrent || request != _gpsRequest) return;
    setState(() => _findingLocation = false);
    if (fix == null) {
      setState(
        () => _error = 'Location is unavailable or permission was denied. Check permissions, search, or move the map.',
      );
      return;
    }
    if (!pointWithinMapBounds(fix.point, configuredMapBounds)) {
      setState(() => _error = 'Current location is outside the service area. Search or move the map to select a location.');
      return;
    }
    await _move(fix.point, approximate: fix.accuracyMeters > 50);
  }

  void _confirm() {
    final point = _point;
    if (point == null || !_selected || _moving || (!widget.allowCoordinatesOnly && (_busy || _resolved.isEmpty))) return;
    Navigator.of(context).pop((point: point, address: _busy ? '' : _resolved));
  }

  void _cancelLocationRequest() {
    _gpsRequest++;
    if (_findingLocation) setState(() => _findingLocation = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pick location'),
        backgroundColor: Fw69Colors.neutralActive,
        foregroundColor: Colors.white,
      ),
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: LayoutBuilder(
          builder: (context, bounds) => Stack(
            children: [
              Column(
                children: [
                  Expanded(
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Listener(
                          onPointerDown: (event) => _pointers.add(event.pointer),
                          onPointerUp: (event) => _pointers.remove(event.pointer),
                          onPointerCancel: (event) => _pointers.remove(event.pointer),
                          onPointerMove: (event) {
                            if (_pointers.length == 1 && event.delta.distance > 0) _manualPan = true;
                            _cancelLocationRequest();
                            _userMoved = true;
                            _reverseRequest++;
                            if (!_moving) setState(() { _moving = true; _busy = false; });
                          },
                          onPointerSignal: (_) {
                            _cancelLocationRequest();
                            _userMoved = true;
                            _reverseRequest++;
                            setState(() { _moving = true; _busy = false; });
                          },
                          child: MapAvailability(
                            builder: _mapView,
                            onUnavailable: () {
                              _map = null;
                              if (mounted) setState(() => _mapFailed = true);
                              if (_moving) {
                                _moving = false;
                                _selected = false;
                                _busy = false;
                              }
                            },
                          ),
                        ),
                        if (!_mapFailed) IgnorePointer(
                          child: Transform.translate(
                            // The shared drawing's tip is at y=32 in its 34px image.
                            offset: Offset(0, widget.pin == LocationPickerPin.fire ? -15 : -20),
                            child: widget.pin == LocationPickerPin.fire ? FutureBuilder(
                              future: incidentMarkerImage(incidentMarkerColor('high')),
                              builder: (context, snapshot) => SizedBox(
                                width: 36,
                                height: 34,
                                child: snapshot.hasData
                                    ? Image.memory(snapshot.data!, width: 36, height: 34)
                                    : null,
                              ),
                            ) : const Icon(Icons.location_on, size: 48, color: Fw69Colors.primary),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Material(
                    color: Theme.of(context).colorScheme.surface,
                    elevation: 8,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: bounds.maxHeight * 0.48),
                      child: SingleChildScrollView(child: SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_busy) const LinearProgressIndicator(),
                            if (_findingLocation) const Text('Finding your location…'),
                            if (_approximate) const Text('Approximate location. Check or adjust the pin before using this location.'),
                            if (_selected && _point != null)
                              Text(_resolved.isNotEmpty ? _resolved : '${_point!.latitude}, ${_point!.longitude}'),
                            if (_error != null)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Text(
                                  _error!,
                                  style: const TextStyle(color: Colors.red),
                                ),
                              ),
                            FilledButton.icon(
                              onPressed: _gpsInFlight ? null : _gps,
                              icon: const Icon(Icons.my_location),
                              label: const Text('Use current location'),
                            ),
                            const SizedBox(height: 14),
                              Wrap(
                                spacing: 12,
                                runSpacing: 8,
                              children: [
                                OutlinedButton(
                                    onPressed: () =>
                                        Navigator.of(context).pop(),
                                    child: const Text('Cancel'),
                                ),
                                FilledButton(
                                    onPressed:
                                        _point != null &&
                                            _selected && !_moving && (widget.allowCoordinatesOnly || (!_busy && _resolved.isNotEmpty))
                                        ? _confirm
                                        : null,
                                    child: Text(
                                      _busy && !widget.allowCoordinatesOnly ? 'Updating…' : 'Use this location',
                                    ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    )),
                    ),
                  ),
                ],
              ),
              Positioned(
                top: 12,
                left: 16,
                right: 16,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: bounds.maxHeight * 0.42),
                  child: SingleChildScrollView(child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Material(
                      elevation: 6,
                      color: Theme.of(context).colorScheme.surface,
                      borderRadius: BorderRadius.circular(16),
                      child: TextField(
                        controller: _search,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) {
                          if (_suggestions.isNotEmpty) {
                            final first = _suggestions.first;
                            FocusScope.of(context).unfocus();
                            _search.text = first.name;
                            _move(first.point);
                          }
                        },
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.search),
                          labelText: 'Search street, place or landmark',
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 18,
                          ),
                        ),
                        onChanged: (value) {
                          _cancelLocationRequest();
                          _searchRequest++;
                          setState(() => _suggestions = []);
                          _debounce?.cancel();
                          _debounce = Timer(
                            const Duration(milliseconds: 350),
                            () => _suggest(value),
                          );
                        },
                      ),
                    ),
                    if (_suggestions.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Material(
                        elevation: 12,
                        color: Theme.of(context).colorScheme.surface,
                        borderRadius: BorderRadius.circular(12),
                        clipBehavior: Clip.antiAlias,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxHeight: bounds.maxHeight * 0.4,
                          ),
                          child: ListView.separated(
                            shrinkWrap: true,
                            itemCount: _suggestions.length,
                            separatorBuilder: (_, _) =>
                                const Divider(height: 1),
                            itemBuilder: (context, index) {
                              final item = _suggestions[index];
                              return ListTile(
                                dense: true,
                                title: Text(
                                  item.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                onTap: () {
                                  FocusScope.of(context).unfocus();
                                  _search.text = item.name;
                                  _move(item.point);
                                },
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ],
                )),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
