import 'package:flutter/material.dart';

import '../app.dart';
import '../models/models.dart';
import '../widgets/bottom_nav.dart';
import 'incident_detail_screen.dart';
import 'incidents_screen.dart';
import 'login_screen.dart';
import 'map_screen.dart';
import 'navigation_screen.dart';
import 'notifications_screen.dart';
import 'profile_screen.dart';
import 'team_screen.dart';

class AppShell extends StatelessWidget {
  const AppShell({super.key});

  @override
  Widget build(BuildContext context) {
    final state = ResponderScope.of(context);
    if (state.restoringSession || state.startupUnavailable) {
      return Scaffold(body: Center(child: state.startupUnavailable
          ? Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('Unable to verify your session. Check your connection.'),
              TextButton(onPressed: state.bootstrapSession, child: const Text('Retry')),
            ])
          : const CircularProgressIndicator()));
    }
    if (!state.signedIn) return const LoginScreen();

    final body = switch (state.tab) {
      AppTab.incidents => const IncidentsScreen(),
      AppTab.map => const MapScreen(),
      AppTab.alerts => const NotificationsScreen(),
      AppTab.team => const TeamScreen(),
      AppTab.profile => const ProfileScreen(),
    };

    return Stack(
      children: [
        Scaffold(
          body: body,
          bottomNavigationBar: state.navigationOpen
              ? null
              : ResponderBottomNav(
                  tab: state.tab,
                  unreadCount: state.unreadCount,
                  onSelect: state.setTab,
                ),
        ),
        if (state.openIncidentId != null && !state.navigationOpen)
          const Positioned.fill(child: IncidentDetailScreen()),
        if (state.navigationOpen) const Positioned.fill(child: NavigationScreen()),
        if (state.pushPermissionDenied)
          const SafeArea(child: Align(alignment: Alignment.topCenter, child: Material(
            color: Colors.amber,
            child: Padding(padding: EdgeInsets.all(8), child: Text('FireWatch alerts are disabled. Enable notifications for this app in Android Settings.')),
          ))),
      ],
    );
  }
}
