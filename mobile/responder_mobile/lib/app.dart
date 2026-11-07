import 'package:flutter/material.dart';

import 'constants.dart';
import 'fw_screen.dart';
import 'screens/app_shell.dart';
import 'state/responder_app_state.dart';

class ResponderApp extends StatefulWidget {
  const ResponderApp({super.key});

  @override
  State<ResponderApp> createState() => _ResponderAppState();
}

class _ResponderAppState extends State<ResponderApp> {
  final ResponderAppState _state = ResponderAppState();

  @override
  void initState() {
    super.initState();
    _state.bootstrapSession();
  }

  @override
  void dispose() {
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
