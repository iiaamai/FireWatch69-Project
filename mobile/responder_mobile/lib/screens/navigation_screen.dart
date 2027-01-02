import 'package:flutter/material.dart';

import '../app.dart';
import '../constants.dart';
import '../data/seed_data.dart';
import '../fw_screen.dart';
import '../models/models.dart';
import '../state/responder_app_state.dart';
import '../widgets/fw_widgets.dart';
import '../widgets/manila_map.dart';

class NavigationScreen extends StatelessWidget {
  const NavigationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = ResponderScope.of(context);
    final incident = state.detailIncident;
    if (incident == null) return const SizedBox.shrink();
    if (!state.useMock) return _LiveNavigationScreen(state: state, incident: incident);

    final phase = state.navigationPhase;
    final showArrival = state.showNavigationArrival;
    final uiPhase = phase == NavigationMockPhase.arrived && state.navigationArrivalDismissed
        ? NavigationMockPhase.rerouted
        : phase;

    return Material(
      color: Fw69Colors.neutralBg,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: ManilaMap(
              interactive: true,
              incidentMarkers: [if (incident.currentMapPoint case final point?) (point: point, severity: incident.severity.name, active: true, responder: false)],
              focus: incident.currentMapPoint,
            ),
          ),
          SafeArea(
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (showArrival)
                  _ArrivedTopBanner(onClose: state.endNavigation)
                else
                  _ManeuverBanner(
                    phase: uiPhase,
                    onClose: state.endNavigation,
                  ),
                Padding(
                  padding: EdgeInsets.fromLTRB(12.w, 10.h, 12.w, 0),
                  child: Row(
                    children: [
                      _Chip(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8.w,
                              height: 8.h,
                              decoration: const BoxDecoration(color: Fw69Colors.statusLiveGps, shape: BoxShape.circle),
                            ),
                            SizedBox(width: 6.w),
                            Text('Navigation preview', style: TextStyle(fontSize: 11.sp, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                      SizedBox(width: 8.w),
                      _Chip(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.local_fire_department, size: 14.sp, color: Fw69Colors.primary),
                            SizedBox(width: 4.w),
                            Text(incident.incidentCode, style: TextStyle(fontSize: 11.sp, fontWeight: FontWeight.w700)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (!showArrival && uiPhase == NavigationMockPhase.offRoute) ...[
                  SizedBox(height: 10.h),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12.w),
                    child: _OffRouteBanner(),
                  ),
                ],
                if (!showArrival && uiPhase == NavigationMockPhase.rerouted) ...[
                  SizedBox(height: 10.h),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12.w),
                    child: _ReroutePill(),
                  ),
                ],
              ],
            ),
          ),
          Positioned(
            right: 12.w,
            bottom: showArrival ? 340.h : 280.h,
            child: Column(
              children: [
                _MapControlButton(icon: Icons.add, onTap: () {}),
                SizedBox(height: 8.h),
                _MapControlButton(icon: Icons.remove, onTap: () {}),
                SizedBox(height: 8.h),
                _MapControlButton(icon: Icons.layers_outlined, onTap: () {}),
              ],
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: showArrival
                ? _ArrivedSheet(
                    incident: incident,
                    onMarkOnScene: () => _confirmOnScene(context, state, incident.id),
                    onNotYet: state.dismissNavigationArrival,
                    onClose: state.endNavigation,
                  )
                : _NavigationSheet(incident: incident, phase: uiPhase),
          ),
        ],
      ),
    );
  }

  static Future<void> _confirmOnScene(
    BuildContext context,
    ResponderAppState state,
    String incidentId,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Mark on scene?'),
        content: const Text(
          'Location is not verified automatically. Command will be notified when you confirm.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Confirm')),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await state.confirmNavigationOnScene(incidentId);
    }
  }
}

class _LiveNavigationScreen extends StatelessWidget {
  const _LiveNavigationScreen({required this.state, required this.incident});

  final ResponderAppState state;
  final AssignedIncident incident;

  @override
  Widget build(BuildContext context) {
    final route = state.navigationRoute;
    final destination = state.navigationDestination ?? incident.currentMapPoint;
    final seconds = state.remainingNavigationSeconds;
    final meters = state.remainingNavigationMeters;
    final eta = seconds == null ? null : (seconds / 60).ceil();
    final distance = meters == null ? null : (meters / 1000).toStringAsFixed(1);
    return Material(
      color: Fw69Colors.neutralBg,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ManilaMap(
            interactive: true,
            compassBottomInset: 300,
            driving: true,
            drivingLocationAvailable: state.navigationDrivingReady,
            drivingPosition: state.navigationPosition,
            travelBearing: state.navigationTravelBearing,
            focus: destination,
            routePoints: state.navigationRemainingLine,
            incidentMarkers: [
              if (destination case final point?) (point: point, severity: incident.severity.name, active: true, responder: false),
            ],
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: EdgeInsets.all(12.w),
                child: Material(
                  color: Fw69Colors.neutralSurface,
                  borderRadius: BorderRadius.circular(12.r),
                  child: Padding(
                    padding: EdgeInsets.all(12.w),
                    child: Row(children: [
                      IconButton(onPressed: state.endNavigation, icon: const Icon(Icons.arrow_back), tooltip: 'End navigation'),
                      Expanded(child: Text('${state.hasDeparted(incident.id) ? 'Route' : 'Route preview'} to ${incident.incidentCode}', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16.sp))),
                    ]),
                  ),
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              top: false,
              child: Material(
                color: Fw69Colors.neutralSurface,
                elevation: 10,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
                child: Padding(
                  padding: EdgeInsets.all(18.w),
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text(
                      eta != null
                          ? '$eta min • $distance km'
                          : state.navigationFindingLocation
                              ? 'Finding your location…'
                              : state.navigationRouteLoading && state.navigationRouteError == null
                                  ? 'Calculating route…'
                                  : 'Route unavailable',
                      style: TextStyle(fontSize: 22.sp, fontWeight: FontWeight.w800),
                    ),
                    SizedBox(height: 6.h),
                    Text(
                      (route != null && state.navigationRouteError != null
                          ? 'Showing the last route. ${state.navigationRouteError}'
                          : state.navigationRouteError) ??
                          (state.navigationFindingLocation
                              ? 'Waiting for a fresh and accurate GPS fix.'
                              : state.navigationRouteLoading
                                  ? (route == null ? 'Calculating route.' : 'Recalculating. Showing the last route.')
                                  : 'Estimated travel time; check conditions on the road.'),
                      style: TextStyle(fontSize: 12.sp, color: Fw69Colors.neutralTextMuted),
                    ),
                    SizedBox(height: 10.h),
                    if (state.navigationShareError case final message?) Text(message),
                    if (state.departureError case final message?) Text(message),
                    if (!state.hasDeparted(incident.id))
                      OutlinedButton(
                        onPressed: () => state.confirmDeparture(incident.id),
                        child: Text(state.departureError == null ? 'Start Navigation · Mark En Route' : 'Retry departure'),
                      ),
                    OutlinedButton(onPressed: state.navigationRouteLoading ? null : () => state.refreshNavigationRoute(force: true), child: const Text('Recalculate route')),
                    SizedBox(height: 8.h),
                    FilledButton(onPressed: () => NavigationScreen._confirmOnScene(context, state, incident.id), child: const Text('Mark On Scene')),
                  ]),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ArrivedTopBanner extends StatelessWidget {
  const _ArrivedTopBanner({required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(12.w, 8.h, 12.w, 0),
      child: Material(
        color: Fw69Colors.neutralText,
        borderRadius: BorderRadius.circular(16.r),
        child: Padding(
          padding: EdgeInsets.fromLTRB(12.w, 12.h, 4.w, 12.h),
          child: Row(
            children: [
              Container(
                width: 40.w,
                height: 40.h,
                decoration: BoxDecoration(
                  color: Fw69Colors.primary.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: Icon(Icons.local_fire_department, color: Fw69Colors.primary, size: 22.sp),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'You have arrived',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15.sp),
                    ),
                    Text(
                      'Inside incident geofence',
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.65), fontSize: 12.sp),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onClose,
                icon: Icon(Icons.close, color: Colors.white, size: 22.sp),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ManeuverBanner extends StatelessWidget {
  const _ManeuverBanner({required this.phase, required this.onClose});

  final NavigationMockPhase phase;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final (instruction, distance, icon) = switch (phase) {
      NavigationMockPhase.offRoute => (
          navigationRecalculatingInstruction,
          navigationRecalculatingDetail,
          Icons.navigation,
        ),
      NavigationMockPhase.rerouted => (
          navigationReroutedInstruction,
          navigationReroutedDistance,
          Icons.turn_right,
        ),
      _ => (
          navigationTurnInstruction,
          navigationTurnDistance,
          Icons.turn_right,
        ),
    };

    return Padding(
      padding: EdgeInsets.fromLTRB(12.w, 8.h, 12.w, 0),
      child: Material(
        color: Fw69Colors.neutralText,
        borderRadius: BorderRadius.circular(16.r),
        child: Padding(
          padding: EdgeInsets.fromLTRB(12.w, 12.h, 8.w, 12.h),
          child: Row(
            children: [
              Container(
                width: 44.w,
                height: 44.h,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: Colors.white, size: 24.sp),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      instruction,
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16.sp, height: 1.2),
                    ),
                    Text(
                      distance,
                      style: TextStyle(
                        color: phase == NavigationMockPhase.offRoute
                            ? Colors.white.withValues(alpha: 0.55)
                            : Fw69Colors.teamDispatchedBorder,
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onClose,
                icon: Icon(Icons.close, color: Colors.white, size: 22.sp),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OffRouteBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Material(
      color: Fw69Colors.alertMediumBg,
      borderRadius: BorderRadius.circular(12.r),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
        child: Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Fw69Colors.alertHighText, size: 20.sp),
            SizedBox(width: 10.w),
            Expanded(
              child: Text(
                navigationOffRouteAlert,
                style: TextStyle(
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w600,
                  color: Fw69Colors.alertMediumText,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReroutePill extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Material(
      color: Fw69Colors.statusInfoRoute,
      borderRadius: BorderRadius.circular(24.r),
      elevation: 2,
      shadowColor: Colors.black26,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.alt_route, color: Colors.white, size: 18.sp),
            SizedBox(width: 8.w),
            Text(
              navigationReroutePill,
              style: TextStyle(color: Colors.white, fontSize: 13.sp, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Fw69Colors.neutralSurface,
      elevation: 2,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(20.r),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
        child: child,
      ),
    );
  }
}

class _MapControlButton extends StatelessWidget {
  const _MapControlButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Fw69Colors.neutralSurface,
      elevation: 2,
      borderRadius: BorderRadius.circular(10.r),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10.r),
        child: SizedBox(
          width: 40.w,
          height: 40.h,
          child: Icon(icon, size: 20.sp, color: Fw69Colors.neutralText),
        ),
      ),
    );
  }
}

class _NavigationSheet extends StatelessWidget {
  const _NavigationSheet({required this.incident, required this.phase});

  final AssignedIncident incident;
  final NavigationMockPhase phase;

  @override
  Widget build(BuildContext context) {
    final (etaMin, distanceKm, arriveLabel, routeBadge) = switch (phase) {
      NavigationMockPhase.offRoute => ('5', '1.0', 'Arrive 17:11 · Follow mode', _RouteBadge.offRoute),
      NavigationMockPhase.rerouted => ('6', '1.0', navigationReroutedArriveLabel, _RouteBadge.rerouted),
      _ => ('${incident.etaMin}', '${incident.distanceKm}', navigationArriveLabel, _RouteBadge.onRoute),
    };

    return Material(
      color: Fw69Colors.neutralSurface,
      elevation: 12,
      borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 16.h),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '$etaMin min',
                    style: TextStyle(fontSize: 32.sp, fontWeight: FontWeight.w800, height: 1),
                  ),
                  SizedBox(width: 10.w),
                  Padding(
                    padding: EdgeInsets.only(bottom: 4.h),
                    child: Text(
                      '· $distanceKm km',
                      style: TextStyle(fontSize: 16.sp, color: Fw69Colors.neutralTextMuted, fontWeight: FontWeight.w600),
                    ),
                  ),
                  const Spacer(),
                  _RouteStatusChip(kind: routeBadge),
                ],
              ),
              SizedBox(height: 6.h),
              Text(
                arriveLabel,
                style: TextStyle(fontSize: 11.sp, color: Fw69Colors.neutralTextMuted, letterSpacing: 0.2),
              ),
              SizedBox(height: 12.h),
              Container(
                padding: EdgeInsets.all(12.w),
                decoration: BoxDecoration(
                  color: Fw69Colors.neutralBg,
                  borderRadius: BorderRadius.circular(12.r),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.traffic, size: 20.sp, color: Fw69Colors.alertHighText),
                    SizedBox(width: 10.w),
                    Expanded(
                      child: Text(
                        navigationTrafficNote,
                        style: TextStyle(fontSize: 12.sp, height: 1.35, color: Fw69Colors.neutralText),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 14.h),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          shortAddress(incident.addressText),
                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.sp),
                        ),
                        SizedBox(height: 4.h),
                        Text(
                          '${incident.teamName} · ${incident.alarm}',
                          style: TextStyle(fontSize: 12.sp, color: Fw69Colors.neutralTextMuted),
                        ),
                      ],
                    ),
                  ),
                  SeverityChip(severity: incident.severity),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _RouteBadge { onRoute, offRoute, rerouted }

class _RouteStatusChip extends StatelessWidget {
  const _RouteStatusChip({required this.kind});

  final _RouteBadge kind;

  @override
  Widget build(BuildContext context) {
    final (bg, border, fg, icon, label) = switch (kind) {
      _RouteBadge.offRoute => (
          Fw69Colors.alertMediumBg,
          Fw69Colors.alertMediumBorder,
          Fw69Colors.alertMediumText,
          Icons.warning_amber_rounded,
          'Off route',
        ),
      _RouteBadge.rerouted => (
          Fw69Colors.teamDispatchedBg,
          Fw69Colors.teamDispatchedBorder,
          Fw69Colors.teamDispatchedText,
          Icons.alt_route,
          'Rerouted',
        ),
      _RouteBadge.onRoute => (
          Fw69Colors.teamAvailableBg,
          Fw69Colors.teamAvailableBorder,
          Fw69Colors.teamAvailableText,
          Icons.route,
          'On route',
        ),
    };

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14.sp, color: fg),
          SizedBox(width: 4.w),
          Text(label, style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w600, color: fg)),
        ],
      ),
    );
  }
}

class _ArrivedSheet extends StatelessWidget {
  const _ArrivedSheet({
    required this.incident,
    required this.onMarkOnScene,
    required this.onNotYet,
    required this.onClose,
  });

  final AssignedIncident incident;
  final VoidCallback onMarkOnScene;
  final VoidCallback onNotYet;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Fw69Colors.neutralSurface,
      elevation: 16,
      borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(20.w, 20.h, 20.w, 16.h),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'You have arrived',
                          style: TextStyle(fontSize: 22.sp, fontWeight: FontWeight.w800, height: 1.1),
                        ),
                        SizedBox(height: 4.h),
                        Text(
                          '${incident.incidentCode} · geofence detected',
                          style: TextStyle(fontSize: 12.sp, color: Fw69Colors.neutralTextMuted),
                        ),
                      ],
                    ),
                  ),
                  Material(
                    color: Fw69Colors.neutralBg,
                    shape: const CircleBorder(),
                    child: InkWell(
                      onTap: onClose,
                      customBorder: const CircleBorder(),
                      child: Padding(
                        padding: EdgeInsets.all(8.w),
                        child: Icon(Icons.close, size: 20.sp, color: Fw69Colors.neutralTextMuted),
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 16.h),
              Container(
                padding: EdgeInsets.all(14.w),
                decoration: BoxDecoration(
                  color: Fw69Colors.teamOnSceneBg,
                  borderRadius: BorderRadius.circular(14.r),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.location_on, color: Fw69Colors.teamOnSceneText, size: 22.sp),
                    SizedBox(width: 10.w),
                    Expanded(
                      child: Text.rich(
                        TextSpan(
                          style: TextStyle(fontSize: 13.sp, height: 1.4, color: Fw69Colors.neutralText),
                          children: [
                            const TextSpan(text: 'You are within the incident area at '),
                            TextSpan(
                              text: shortAddress(incident.addressText),
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                            const TextSpan(text: '. Mark On Scene?'),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 16.h),
              GestureDetector(
                onLongPress: onMarkOnScene,
                onTap: onMarkOnScene,
                child: Container(
                  padding: EdgeInsets.symmetric(vertical: 14.h),
                  decoration: BoxDecoration(
                    color: Fw69Colors.teamOnSceneText,
                    borderRadius: BorderRadius.circular(28.r),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.location_on, color: Colors.white, size: 20.sp),
                          SizedBox(width: 8.w),
                          Text(
                            'Mark On Scene',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 15.sp,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 4.h),
                      Text(
                        'HOLD TO CONFIRM',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.75),
                          fontSize: 10.sp,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: 10.h),
              OutlinedButton(
                onPressed: onNotYet,
                style: OutlinedButton.styleFrom(
                  minimumSize: Size(double.infinity, 48.h),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24.r)),
                  side: const BorderSide(color: Fw69Colors.neutralBorder),
                ),
                child: Text('Not yet', style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
