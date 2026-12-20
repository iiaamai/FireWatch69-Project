import 'dart:async';

import 'package:flutter/material.dart';

import 'map_outage_notice.dart';

typedef MapSurfaceBuilder = Widget Function(VoidCallback loaded, VoidCallback failed);

class MapAvailability extends StatefulWidget {
  const MapAvailability({super.key, required this.builder, this.onUnavailable});
  final MapSurfaceBuilder builder;
  final VoidCallback? onUnavailable;

  @override
  State<MapAvailability> createState() => _MapAvailabilityState();
}

class _MapAvailabilityState extends State<MapAvailability> {
  Timer? _timeout;
  bool _failed = false;
  int _attempt = 0;

  @override
  void initState() {
    super.initState();
    _watch();
  }

  void _watch() {
    _timeout?.cancel();
    _timeout = Timer(const Duration(seconds: 20), _fail);
  }

  void _loaded() => _timeout?.cancel();

  void _fail() {
    if (!mounted || _failed) return;
    _timeout?.cancel();
    widget.onUnavailable?.call();
    setState(() => _failed = true);
  }

  void _retry() {
    setState(() { _failed = false; _attempt++; });
    _watch();
  }

  @override
  void dispose() {
    _timeout?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) return MapOutageNotice(onRetry: _retry);
    return KeyedSubtree(key: ValueKey(_attempt), child: widget.builder(_loaded, _fail));
  }
}
