import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter/services.dart';

import 'http_client.dart';
import 'push_event_guard.dart';

class PushNotificationsService {
  PushNotificationsService({required this.platform});

  final String platform;
  final HttpClient _http = HttpClient();
  static const _foreground = MethodChannel(
    'firewatch/foreground_notifications',
  );
  final _eventGuard = PushEventGuard();
  StreamSubscription<String>? _tokenChanges;
  StreamSubscription<String>? _unregistered;
  StreamSubscription<RemoteMessage>? _messages;
  StreamSubscription<RemoteMessage>? _opened;
  String? _token;
  String? _pendingToken;
  Future<void>? _registering;
  Future<void>? _starting;
  bool _active = false;
  int _generation = 0;

  bool get _android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<bool?> notificationPermissionGranted() async {
    if (Firebase.apps.isEmpty) return null;
    try {
      final settings = await FirebaseMessaging.instance
          .getNotificationSettings();
      return settings.authorizationStatus != AuthorizationStatus.denied;
    } catch (_) {
      return null;
    }
  }

  Future<void> start({
    required void Function(String?) onOpen,
    required void Function() onMessage,
    required void Function(bool) onPermission,
  }) {
    if (_starting != null) return _starting!;
    final generation = _generation;
    final work = _start(
      generation: generation,
      onOpen: onOpen,
      onMessage: onMessage,
      onPermission: onPermission,
    );
    _starting = work;
    return work.whenComplete(() {
      if (identical(_starting, work)) _starting = null;
    });
  }

  Future<void> _start({
    required int generation,
    required void Function(String?) onOpen,
    required void Function() onMessage,
    required void Function(bool) onPermission,
  }) async {
    bool current() => generation == _generation;
    try {
      final env = dotenv.isInitialized ? dotenv.env : const <String, String>{};
      if (Firebase.apps.isEmpty) {
        if (_android) {
          // Google Services generates the package-specific native defaults.
          // Passing another app's dotenv credentials can throw duplicate-app.
          await Firebase.initializeApp();
        } else {
          final apiKey = (env['FIREBASE_API_KEY'] ?? '').trim();
          final appId = (env['FIREBASE_APP_ID'] ?? '').trim();
          final senderId = (env['FIREBASE_MESSAGING_SENDER_ID'] ?? '').trim();
          final projectId = (env['FIREBASE_PROJECT_ID'] ?? '').trim();
          if ([
            apiKey,
            appId,
            senderId,
            projectId,
          ].any((value) => value.isEmpty)) {
            return;
          }
          await Firebase.initializeApp(
            options: FirebaseOptions(
              apiKey: apiKey,
              appId: appId,
              messagingSenderId: senderId,
              projectId: projectId,
            ),
          );
        }
      }
      if (!current()) return;
      final expectedProject = (env['FIREBASE_PROJECT_ID'] ?? '').trim();
      if (expectedProject.isNotEmpty &&
          Firebase.app().options.projectId != expectedProject) {
        debugPrint(
          'FireWatch push: Firebase project mismatch; registration skipped.',
        );
        return;
      }
      final messaging = FirebaseMessaging.instance;
      if (_android) await _foreground.invokeMethod<void>('prepare');
      final permission = _active
          ? await messaging.getNotificationSettings()
          : await messaging.requestPermission();
      if (!current()) return;
      final granted =
          permission.authorizationStatus != AuthorizationStatus.denied;
      onPermission(granted);
      if (!granted) {
        await _detachListeners();
        await _registering;
        if (_token != null) await _remove(_token!);
        return;
      }
      if (!_active) {
        _active = true;
        _foreground.setMethodCallHandler((call) async {
          if (call.method == 'open' && current() && _active) {
            await _openNativeTap(onOpen);
          }
        });
        _messages = FirebaseMessaging.onMessage.listen((message) {
          if (!current() || !_active) return;
          final id = PushEventGuard.eventId(
            message.data['notificationId'],
            message.messageId,
          );
          if (!_eventGuard.accept(id)) return;
          onMessage();
          _foreground
              .invokeMethod<void>('show', {
                'id': id,
                'incidentId': PushEventGuard.incidentId(
                  message.data['incidentId'],
                ),
                'title': message.notification?.title ?? 'FireWatch 69',
                'body':
                    message.notification?.body ??
                    'You have a new notification.',
              })
              .catchError(
                (_) => debugPrint('FireWatch push: foreground display failed.'),
              );
        });
        _opened = FirebaseMessaging.onMessageOpenedApp.listen((message) {
          if (current() && _active)
            onOpen(PushEventGuard.incidentId(message.data['incidentId']));
        });
        _tokenChanges = messaging.onRegistered.listen(
          (id) => unawaited(_register(id, generation)),
        );
        _unregistered = messaging.onUnregistered.listen((id) {
          if (current() && _active) unawaited(_remove(id));
        });
      }

      // Handle taps before waiting on registration.
      final initial = await messaging.getInitialMessage();
      if (!current() || !_active) return;
      if (initial != null)
        onOpen(PushEventGuard.incidentId(initial.data['incidentId']));
      if (_android) await _openNativeTap(onOpen);
      if (!current() || !_active) return;

      // Register for restored sessions too; a failed network registration can
      // retry on resume. Native FID covers a callback sent before subscription.
      try {
        await messaging.register();
        if (current() && _android) {
          final id = await _foreground.invokeMethod<String>('installationId');
          if (id != null) await _register(id, generation);
        }
      } catch (error) {
        _logFailure('FCM registration', error);
      }
      if (!current() || !_active) return;
    } catch (error) {
      _logFailure('startup', error);
    }
  }

  Future<void> _openNativeTap(void Function(String?) onOpen) async {
    final generation = _generation;
    try {
      final tap = await _foreground.invokeMapMethod<String, dynamic>(
        'takeInitialTap',
      );
      if (generation == _generation && _active && tap != null) {
        onOpen(PushEventGuard.incidentId(tap['incidentId']));
      }
    } catch (error) {
      _logFailure('notification tap', error);
    }
  }

  Future<void> _register(String id, int generation) async {
    if (!_active || generation != _generation || id.isEmpty) return;
    // An SDK callback and the native fallback may return the same ID.
    if (_token == id) return;
    if (_pendingToken == id) {
      await _registering;
      return;
    }
    await _registering;
    if (!_active || generation != _generation || _token == id) return;
    if (_pendingToken == id) {
      await _registering;
      return;
    }
    _pendingToken = id;
    final registration = _postRegistration(id);
    _registering = registration;
    await registration;
    if (identical(_registering, registration)) {
      _registering = null;
      _pendingToken = null;
    }
  }

  Future<void> _postRegistration(String token) async {
    try {
      await _http.postJson(
        '/notifications/push-target',
        body: {'token': token, 'platform': platform},
      );
      final oldToken = _token;
      _token = token;
      if (oldToken != null && oldToken != token) await _remove(oldToken);
    } catch (error) {
      _logFailure('server registration', error);
    }
  }

  Future<void> _remove(String token) async {
    try {
      await _http.postJson(
        '/notifications/push-target/remove',
        body: {'token': token},
      );
      if (_token == token) _token = null;
    } catch (error) {
      _logFailure('server unregistration', error);
    }
  }

  Future<void> _detachListeners() async {
    _active = false;
    _foreground.setMethodCallHandler(null);
    await _tokenChanges?.cancel();
    await _unregistered?.cancel();
    await _messages?.cancel();
    await _opened?.cancel();
    _tokenChanges = null;
    _unregistered = null;
    _messages = null;
    _opened = null;
  }

  Future<void> stop() async {
    ++_generation;
    await _detachListeners();
    await _starting;
    await _registering;
    final token = _token;
    if (token != null) await _remove(token);
    _token = null;
    _eventGuard.clear();
    if (Firebase.apps.isNotEmpty) {
      try {
        await FirebaseMessaging.instance.unregister();
      } catch (error) {
        _logFailure('FCM unregistration', error);
      }
    }
  }

  void _logFailure(String stage, Object error) {
    // Do not print underlying exception text, credentials or installation IDs.
    final code = error is FirebaseException
        ? error.code
        : error is ApiException
        ? error.statusCode
        : null;
    debugPrint(
      'FireWatch push: $stage failed${code == null ? '' : ' ($code)'}.',
    );
  }
}
