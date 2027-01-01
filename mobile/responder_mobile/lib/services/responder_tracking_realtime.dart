import 'package:socket_io_client/socket_io_client.dart' as io;

import '../config/app_config.dart';

class ResponderTrackingRealtime {
  io.Socket? _socket;
  bool _connecting = false;
  int _generation = 0;

  bool get connected => _socket?.connected == true;

  Future<void> connect({
    required Future<String?> Function() readToken,
    required void Function() onConnected,
    required void Function(Map<String, dynamic>) onUpdate,
  }) async {
    if (connected || _connecting) return;
    _connecting = true;
    final generation = _generation;
    try {
      final token = await readToken();
      if (generation != _generation || token == null || token.isEmpty) return;
      _socket?.dispose();
      final socket = io.io(Uri.parse(AppConfig.apiBaseUrl).origin, io.OptionBuilder()
          .setTransports(['websocket']).setAuth({'token': token})
          .enableForceNew().disableAutoConnect().disableReconnection().setTimeout(5000).build());
      _socket = socket;
      bool current() => identical(_socket, socket) && generation == _generation;
      socket.onConnect((_) { if (current()) onConnected(); });
      socket.on('tracking:update', (data) {
        if (current() && data is Map && data['row'] is Map) {
          onUpdate(Map<String, dynamic>.from(data['row'] as Map));
        }
      });
      socket.connect();
    } on Exception {
      // The REST fallback stays active if the socket cannot connect.
    } finally {
      if (generation == _generation) _connecting = false;
    }
  }

  void stop() {
    _generation++;
    _connecting = false;
    _socket?.dispose();
    _socket = null;
  }
}
