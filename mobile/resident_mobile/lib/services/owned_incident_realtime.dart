import 'package:socket_io_client/socket_io_client.dart' as io;

import '../config/app_config.dart';

/// Owner-scoped invalidation only. REST remains authoritative; no incident
/// details are trusted from a socket event.
class OwnedIncidentRealtime {
  io.Socket? _socket;
  bool _connecting = false;
  int _generation = 0;

  bool get connected => _socket?.connected == true;
  void Function(Map<String, dynamic>)? onTracking;

  Future<void> ensureConnected({
    required Future<String?> Function() readToken,
    required void Function() onChanged,
  }) async {
    if (connected || _connecting) return;
    final generation = _generation;
    _connecting = true;
    try {
      final token = await readToken();
      if (generation != _generation) return;
      if (token == null || token.isEmpty) {
        _connecting = false;
        return;
      }
      _socket?.dispose();
      final api = Uri.parse(AppConfig.apiBaseUrl);
      final socket = io.io(
        api.origin,
        io.OptionBuilder()
            .setTransports(['websocket'])
            .setAuth({'token': token})
            .enableForceNew()
            .disableAutoConnect()
            .disableReconnection()
            .setTimeout(5000)
            .build(),
      );
      _socket = socket;
      bool current() => generation == _generation && identical(_socket, socket);
      socket.onConnect((_) {
        if (current()) {
          _connecting = false;
          onChanged();
        }
      });
      socket.onConnectError((_) {
        if (current()) _connecting = false;
      });
      socket.onDisconnect((_) {
        if (current()) _connecting = false;
      });
      socket.on('resident:incident:changed', (data) {
        if (current() && data is Map && data['incidentId'] is String) {
          onChanged();
        }
      });
      socket.on('tracking:update', (data) {
        if (current() && data is Map) onTracking?.call(Map<String, dynamic>.from(data));
      });
      socket.on('tracking:invalidate', (data) {
        if (current() && data is Map) onTracking?.call({'kind': 'invalidate', 'incidentId': data['incidentId']});
      });
      socket.connect();
    } catch (_) {
      if (generation == _generation) _connecting = false;
    } finally {
      if (generation == _generation && _socket == null) _connecting = false;
    }
  }

  void stop() {
    _generation++;
    _connecting = false;
    _socket?.dispose();
    _socket = null;
  }
}
