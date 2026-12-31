import 'package:flutter/material.dart';

import 'constants.dart';
import 'fw_screen.dart';
import 'screens/app_shell.dart';
import 'services/session_guard.dart';
import 'state/responder_app_state.dart';

class ResponderApp extends StatefulWidget {
  const ResponderApp({super.key});

  @override
  State<ResponderApp> createState() => _ResponderAppState();
}

class _ResponderAppState extends State<ResponderApp> with WidgetsBindingObserver {
  final ResponderAppState _state = ResponderAppState();
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  bool _sessionDialogOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _state.onSessionExpired = _showSessionExpired;
    SessionGuard.shared.onSessionExpired = _showSessionExpired;
    _state.bootstrapSession();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Android's GPS permission dialog makes the app inactive without moving
    // it to the background. Keep that one acquisition alive until answered.
    if (state == AppLifecycleState.inactive) return;
    _state.setTrackingForeground(state == AppLifecycleState.resumed);
  }

  Future<void> _showSessionExpired() async {
    if (_sessionDialogOpen) return;
    _sessionDialogOpen = true;
    final ctx = _navigatorKey.currentContext;
    if (ctx == null) {
      await _state.signOut();
      _sessionDialogOpen = false;
      return;
    }
    await showDialog<void>(
      context: ctx,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Session expired'),
        content: const Text('Your session expired. Sign in again.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Sign in'),
          ),
        ],
      ),
    );
    _sessionDialogOpen = false;
    if (mounted) {
      await _state.signOut();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ResponderScope(
      state: _state,
      child: ListenableBuilder(
        listenable: _state,
        builder: (context, _) {
          return ScreenUtilInit(
            designSize: Fw69Design.size,
            minTextAdapt: true,
            splitScreenMode: true,
            builder: (context, child) {
              return MaterialApp(
                navigatorKey: _navigatorKey,
                debugShowCheckedModeBanner: false,
                title: 'FireWatch 69 Responder',
                theme: Fw69Theme.light(),
                home: child ?? const AppShell(),
              );
            },
            child: const AppShell(),
          );
        },
      ),
    );
  }
}

class ResponderScope extends InheritedNotifier<ResponderAppState> {
  const ResponderScope({super.key, required ResponderAppState state, required super.child})
      : super(notifier: state);

  static ResponderAppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<ResponderScope>();
    assert(scope != null, 'ResponderScope not found');
    return scope!.notifier!;
  }
}
