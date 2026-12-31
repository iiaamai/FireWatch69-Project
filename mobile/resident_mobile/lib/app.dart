import 'package:flutter/material.dart';

import 'constants.dart';
import 'fw_screen.dart';
import 'screens/app_shell.dart';
import 'services/session_guard.dart';
import 'state/resident_app_state.dart';

class ResidentApp extends StatefulWidget {
  const ResidentApp({super.key});

  @override
  State<ResidentApp> createState() => _ResidentAppState();
}

class _ResidentAppState extends State<ResidentApp> with WidgetsBindingObserver {
  late final ResidentAppState _state = ResidentAppState();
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
    _state.setAppForeground(false);
    _state.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _state.setAppForeground(state == AppLifecycleState.resumed);
  }

  @override
  Widget build(BuildContext context) {
    return ResidentScope(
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
                title: 'FireWatch 69 Resident',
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
