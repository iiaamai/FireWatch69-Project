import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'http_client.dart';

class PushNotificationsService {
  PushNotificationsService({required this.platform});

  final String platform;
  final HttpClient _http = HttpClient();
  StreamSubscription<String>? _tokenChanges;
  StreamSubscription<String>? _unregistered;
  StreamSubscription<RemoteMessage>? _messages;
  StreamSubscription<RemoteMessage>? _opened;
  String? _token;
  Future<void>? _registering;
  bool _active = false;

  Future<void> start({
    required void Function(String?) onOpen,
    required void Function() onMessage,
  }) async {
    if (_active || !dotenv.isInitialized) return;
    final env = dotenv.env;
    final apiKey = (env['FIREBASE_API_KEY'] ?? '').trim();
    final appId = (env['FIREBASE_APP_ID'] ?? '').trim();
    final senderId = (env['FIREBASE_MESSAGING_SENDER_ID'] ?? '').trim();
    final projectId = (env['FIREBASE_PROJECT_ID'] ?? '').trim();
    if ([apiKey, appId, senderId, projectId].any((value) => value.isEmpty)) {
      return;
    }
    _active = true;
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: FirebaseOptions(
            apiKey: apiKey,
            appId: appId,
            messagingSenderId: senderId,
            projectId: projectId,
          ),
        );
      }
      final messaging = FirebaseMessaging.instance;
      final permission = await messaging.requestPermission();
      if (!_active) return;
      if (permission.authorizationStatus == AuthorizationStatus.denied) {
        _active = false;
        return;
      }
      _messages = FirebaseMessaging.onMessage.listen((_) => onMessage());
      _opened = FirebaseMessaging.onMessageOpenedApp.listen(
        (message) => onOpen(message.data['incidentId']),
      );
      _tokenChanges = messaging.onRegistered.listen(
        (id) => _registering = _register(id),
      );
      _unregistered = messaging.onUnregistered.listen(
        (id) => unawaited(_remove(id)),
      );
      await messaging.register();
      final initial = await messaging.getInitialMessage();
      if (initial != null) onOpen(initial.data['incidentId']);
    } catch (_) {
      // Push is optional; in-app notifications and incident workflows continue.
      _active = false;
    }
  }

  Future<void> _register(String token) async {
    if (!_active || token.isEmpty) return;
    try {
      await _http.postJson(
        '/notifications/push-target',
        body: {'token': token, 'platform': platform},
      );
      _token = token;
    } catch (_) {
      // A later sign-in or token refresh can retry registration.
    }
  }

  Future<void> _remove(String token) async {
    try {
      await _http.postJson(
        '/notifications/push-target/remove',
        body: {'token': token},
      );
      if (_token == token) _token = null;
    } catch (_) {
      // Sign-out and subsequent registration still keep account scope enforced.
    }
  }

  Future<void> stop() async {
    _active = false;
    await _tokenChanges?.cancel();
    await _unregistered?.cancel();
    await _messages?.cancel();
    await _opened?.cancel();
    await _registering;
    final token = _token;
    _token = null;
    try {
      if (token != null) {
        await _http.postJson(
          '/notifications/push-target/remove',
          body: {'token': token},
        );
      }
    } catch (_) {
      // Removing the Firebase registration below still stops device delivery.
    } finally {
      if (Firebase.apps.isNotEmpty) {
        try {
          await FirebaseMessaging.instance.unregister();
        } catch (_) {
          /* Firebase may be unavailable offline. */
        }
      }
    }
  }
}
