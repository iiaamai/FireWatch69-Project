import 'package:flutter/material.dart';

import '../fw_screen.dart';


import '../constants.dart';
import '../models/models.dart';
import '../state/resident_app_state.dart';
import 'home_screen.dart';
import 'login_screen.dart';
import 'map_alerts_reports.dart';
import 'profile_report.dart';

class AppShell extends StatelessWidget {
  const AppShell({super.key});

  static const _tabNames = {
    AppRouteName.home,
    AppRouteName.map,
    AppRouteName.alerts,
    AppRouteName.reports,
    AppRouteName.profile,
    AppRouteName.myReport,
  };

  @override
  Widget build(BuildContext context) {
    final app = ResidentScope.of(context);
    if (app.restoringSession || app.startupUnavailable) {
      return Scaffold(body: Center(child: app.startupUnavailable
          ? Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('Unable to verify your session. Check your connection.'),
              TextButton(onPressed: app.bootstrapSession, child: const Text('Retry')),
            ])
          : const CircularProgressIndicator()));
    }
    final showNav = app.role != null && _tabNames.contains(app.screen.name);

    return ColoredBox(
      color: Fw69Colors.neutralBg,
      child: SafeArea(
        child: Column(
          children: [
            if (app.isVerified && app.pushPermissionDenied)
              const Material(color: Colors.amber, child: SafeArea(child: Padding(
                padding: EdgeInsets.all(8),
                child: Text('FireWatch alerts are disabled. Enable notifications for this app in Android Settings.'),
              ))),
            if (app.bannerText != null)
              Material(
                color: Fw69Colors.neutralActive,
                child: ListTile(
                  title: Text(app.bannerText!, style: TextStyle(color: Fw69Colors.neutralOnDark)),
                  trailing: IconButton(
                    icon: const Icon(Icons.close, color: Fw69Colors.neutralOnDark),
                    onPressed: app.dismissBanner,
                  ),
                  onTap: () {
                    final id = app.bannerIncidentId;
                    app.dismissBanner();
                    if (id != null) app.navigate(AppRoute.detail(id));
                  },
                ),
              ),
            Expanded(
              child: Scaffold(
                appBar: _tabAppBar(app),
                body: _screen(app),
              ),
            ),
            if (showNav) _BottomNav(app: app),
          ],
        ),
      ),
    );
  }

  PreferredSizeWidget? _tabAppBar(ResidentAppState app) {
    final name = app.screen.name;
    if (!_tabNames.contains(name)) return null;

    if (name == AppRouteName.home) {
      return _HomeAppBar(app: app);
    }

    if (name == AppRouteName.map) {
      return null;
    }

    if (name == AppRouteName.alerts && app.isVerified) {
      return _AlertsAppBar(app: app);
    }

    if (name == AppRouteName.reports && app.isVerified) {
      return const _MyReportsAppBar();
    }

    if (name == AppRouteName.profile && app.isVerified) {
      return const _ProfileAppBar();
    }

    final title = switch (name) {
      AppRouteName.alerts => 'Fire alerts',
      AppRouteName.reports => 'My reports',
      AppRouteName.profile => 'Profile',
      AppRouteName.myReport => 'My report',
      _ => '',
    };

    return AppBar(
      automaticallyImplyLeading: false,
      title: Text(title),
    );
  }

  Widget _screen(ResidentAppState app) {
    final s = app.screen;
    return switch (s.name) {
      AppRouteName.login => const LoginScreen(),
      AppRouteName.home => const HomeScreen(),
      AppRouteName.map => MapScreen(focusId: s.focusId),
      AppRouteName.alerts => const AlertsScreen(),
      AppRouteName.reports => const MyReportsScreen(),
      AppRouteName.profile => const ProfileScreen(),
      AppRouteName.myReport => const GuestMyReportScreen(),
      AppRouteName.detail => IncidentDetailScreen(id: s.id ?? ''),
      AppRouteName.tracking => TrackingScreen(id: s.id ?? ''),
      AppRouteName.report => const ReportFireScreen(),
    };
  }
}

class _HomeAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _HomeAppBar({required this.app});

  final ResidentAppState app;

  @override
  Size get preferredSize => Size.fromHeight(fw69AppBarHeight);

  @override
  Widget build(BuildContext context) {
    if (app.isGuest) {
      return AppBar(
        automaticallyImplyLeading: false,
        toolbarHeight: fw69AppBarHeight,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Browsing as guest',
              style: TextStyle(fontSize: 11.sp, fontWeight: FontWeight.w500, color: Fw69Colors.neutralTextMuted),
            ),
            Row(
              children: [
                Icon(Icons.place_outlined, size: 12.sp, color: Fw69Colors.neutralTextMuted),
                SizedBox(width: 4.w),
                Text(
                  'Brgy. 69, Tondo, Manila',
                  style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            onPressed: app.signOut,
            icon: Icon(Icons.login, size: 16.sp),
            label: Text('Log in'),
          ),
        ],
      );
    }

    final alerts = app.activeNearby;
    final hour = DateTime.now().hour;
    final greet = hour < 12 ? 'Good morning' : hour < 18 ? 'Good afternoon' : 'Good evening';

    return AppBar(
      automaticallyImplyLeading: false,
      toolbarHeight: fw69AppBarHeight,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.place_outlined, size: 12.sp, color: Fw69Colors.neutralTextMuted),
              SizedBox(width: 4.w),
              Text(
                'Brgy. 69, Tondo, Manila',
                style: TextStyle(fontSize: 11.sp, fontWeight: FontWeight.w500, color: Fw69Colors.neutralTextMuted),
              ),
            ],
          ),
          Text(
            '$greet, ${app.profile.firstName}',
            style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.w800),
          ),
        ],
      ),
      actions: [
        Padding(
          padding: EdgeInsets.only(right: 12.w),
          child: IconButton.outlined(
            style: IconButton.styleFrom(
              side: const BorderSide(color: Fw69Colors.neutralBorder),
              foregroundColor: Fw69Colors.neutralText,
            ),
            onPressed: () => app.goTab(const AppRoute.alerts()),
            icon: Badge(
              isLabelVisible: alerts.isNotEmpty,
              backgroundColor: Fw69Colors.primary,
              label: Text(
                '${alerts.length}',
                style: TextStyle(fontSize: 10.sp, fontWeight: FontWeight.w700),
              ),
              child: Icon(Icons.notifications_outlined, size: 22.sp),
            ),
          ),
        ),
      ],
    );
  }
}

class _ProfileAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _ProfileAppBar();

  @override
  Size get preferredSize => Size.fromHeight(fw69AppBarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      automaticallyImplyLeading: false,
      toolbarHeight: preferredSize.height,
      title: Text('Profile', style: TextStyle(fontSize: 20.sp, fontWeight: FontWeight.w800)),
    );
  }
}

class _MyReportsAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _MyReportsAppBar();

  @override
  Size get preferredSize => Size.fromHeight(76.h);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      automaticallyImplyLeading: false,
      toolbarHeight: preferredSize.height,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('My reports', style: TextStyle(fontSize: 20.sp, fontWeight: FontWeight.w800)),
          SizedBox(height: 2.h),
          Text(
            "Fire incidents you've reported",
            style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w500, color: Fw69Colors.neutralTextMuted),
          ),
        ],
      ),
    );
  }
}

class _AlertsAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _AlertsAppBar({required this.app});

  final ResidentAppState app;

  @override
  Size get preferredSize => Size.fromHeight(108.h);

  @override
  Widget build(BuildContext context) {
    final withinKm = app.activeFiresWithin1Km;
    final refreshed = MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(app.alertsLastRefreshed),
    );

    return AppBar(
      automaticallyImplyLeading: false,
      toolbarHeight: preferredSize.height,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Fire alerts', style: TextStyle(fontSize: 20.sp, fontWeight: FontWeight.w800)),
          SizedBox(height: 2.h),
          Text(
            '$withinKm active fires within 1 km of you',
            style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w500, color: Fw69Colors.neutralTextMuted),
          ),
          SizedBox(height: 6.h),
          Row(
            children: [
              Container(
                width: 6.w,
                height: 6.h,
                decoration: const BoxDecoration(color: Fw69Colors.primary, shape: BoxShape.circle),
              ),
              SizedBox(width: 6.w),
              Expanded(
                child: Text(
                  'Live · last refreshed $refreshed · pull down to refresh',
                  style: TextStyle(fontSize: 11.sp, color: Fw69Colors.neutralTextMuted),
                ),
              ),
            ],
          ),
        ],
      ),
      actions: [
        IconButton(
          onPressed: app.refreshAlertsFeed,
          icon: Icon(Icons.refresh, size: 22.sp),
          style: IconButton.styleFrom(
            backgroundColor: Fw69Colors.neutralBg,
            foregroundColor: Fw69Colors.neutralText,
          ),
        ),
        SizedBox(width: 8.w),
      ],
    );
  }
}

class _BottomNav extends StatelessWidget {
  const _BottomNav({required this.app});

  final ResidentAppState app;

  static const _inactiveColor = Color(0xFF9CA3AF);

  @override
  Widget build(BuildContext context) {
    final guest = app.isGuest;
    final items = guest
        ? const [
            (AppRouteName.home, Icons.home_outlined, 'Home'),
            (AppRouteName.map, Icons.map_outlined, 'Map'),
            (AppRouteName.myReport, Icons.assignment_outlined, 'My Report'),
          ]
        : const [
            (AppRouteName.home, Icons.home_outlined, 'Home'),
            (AppRouteName.map, Icons.map_outlined, 'Map'),
            (AppRouteName.alerts, Icons.notifications_outlined, 'Alerts'),
            (AppRouteName.reports, Icons.assignment_outlined, 'My Reports'),
            (AppRouteName.profile, Icons.person_outline, 'Profile'),
          ];

    final current = app.screen.name;
    final alertCount = app.activeNearby.length;

    return Material(
      color: Fw69Colors.neutralSurface,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: Fw69Colors.neutralBorder)),
        ),
        child: SizedBox(
          height: 64.h,
          child: Row(
            children: [
              for (final item in items)
                Expanded(
                  child: InkWell(
                    onTap: () {
                      final route = switch (item.$1) {
                        AppRouteName.home => const AppRoute.home(),
                        AppRouteName.map => const AppRoute.map(),
                        AppRouteName.alerts => const AppRoute.alerts(),
                        AppRouteName.reports => const AppRoute.reports(),
                        AppRouteName.profile => const AppRoute.profile(),
                        AppRouteName.myReport => const AppRoute.myReport(),
                        _ => const AppRoute.home(),
                      };
                      app.goTab(route);
                    },
                    child: _BottomNavItem(
                      icon: item.$2,
                      label: item.$3,
                      selected: current == item.$1,
                      badge: item.$1 == AppRouteName.alerts ? alertCount : 0,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BottomNavItem extends StatelessWidget {
  const _BottomNavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.badge,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final int badge;

  @override
  Widget build(BuildContext context) {
    final color = selected ? Fw69Colors.neutralText : _BottomNav._inactiveColor;

    return Stack(
      alignment: Alignment.topCenter,
      children: [
        if (selected)
          Positioned(
            top: 0,
            child: Container(
              width: 32.w,
              height: 3.h,
              decoration: BoxDecoration(
                color: Fw69Colors.neutralActive,
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(4.r)),
              ),
            ),
          ),
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(icon, color: color, size: 24.sp),
                if (badge > 0)
                  Positioned(
                    right: -10.w,
                    top: -6.h,
                    child: Container(
                      constraints: BoxConstraints(minWidth: 18.w, minHeight: 18.h),
                      padding: EdgeInsets.symmetric(horizontal: 4.w),
                      decoration: BoxDecoration(
                        color: Fw69Colors.primary,
                        borderRadius: BorderRadius.circular(9.r),
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: Text(
                        '$badge',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white, fontSize: 10.sp, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
              ],
            ),
            SizedBox(height: 4.h),
            Text(
              label,
              style: TextStyle(fontSize: 11.sp, fontWeight: FontWeight.w600, color: color),
            ),
          ],
        ),
      ],
    );
  }
}
