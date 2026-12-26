import 'package:flutter/material.dart';

import '../fw_screen.dart';

import '../constants.dart';
import '../models/models.dart';
import '../state/resident_app_state.dart';
import '../widgets/fw_widgets.dart';
import '../widgets/manila_map.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = ResidentScope.of(context);
    if (app.isGuest) return const _GuestHome();
    return const _VerifiedHome();
  }
}

class _VerifiedHome extends StatelessWidget {
  const _VerifiedHome();

  @override
  Widget build(BuildContext context) {
    final app = ResidentScope.of(context);
    final active = app.myIncident?.status.isActive == true ? app.myIncident : null;
    final alerts = app.activeNearby;

    return ListView(
      padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, fw69NavClearance),
      children: [
        SosButton(onPressed: () => app.navigate(const AppRoute.report())),
        if (active != null) ...[
          SizedBox(height: 12.h),
          _ActiveReportCard(incident: active),
        ],
        SizedBox(height: 24.h),
        _AroundYouCard(count: alerts.length),
        SizedBox(height: 24.h),
        Row(
          children: [
            Expanded(
              child: Text(
                'Nearby fire alerts',
                style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w800),
              ),
            ),
            _HomeLinkPill(
              label: 'See all ${alerts.length} ›',
              onPressed: () => app.goTab(const AppRoute.alerts()),
            ),
          ],
        ),
        ...alerts.take(3).map((i) => _AlertRow(incident: i)),
        SizedBox(height: 24.h),
        Text(
          'Latest incident updates',
          style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w800),
        ),
        SizedBox(height: 4.h),
        ...app.recentUpdates.map((u) => _UpdateCard(item: u)),
      ],
    );
  }
}

class _GuestHome extends StatelessWidget {
  const _GuestHome();

  @override
  Widget build(BuildContext context) {
    final app = ResidentScope.of(context);
    final active = app.myIncident?.status.isActive == true ? app.myIncident : null;
    final alerts = app.activeNearby;

    return ListView(
      padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, fw69NavClearance),
      children: [
        SosButton(onPressed: () => app.navigate(const AppRoute.report())),
        if (active != null) ...[
          SizedBox(height: 12.h),
          _ActiveReportCard(incident: active, guest: true),
        ],
        SizedBox(height: 24.h),
        _AroundYouCard(count: alerts.length),
        SizedBox(height: 24.h),
        Text(
          'Nearby fire alerts',
          style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w800),
        ),
        ...alerts.map((i) => _AlertRow(incident: i)),
      ],
    );
  }
}

class _AroundYouCard extends StatelessWidget {
  const _AroundYouCard({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final app = ResidentScope.of(context);
    return Container(
      decoration: BoxDecoration(
        color: Fw69Colors.neutralSurface,
        border: Border.all(color: Fw69Colors.neutralBorder),
        borderRadius: BorderRadius.circular(16.r),
      ),
      padding: EdgeInsets.all(16.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Around you', style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w800)),
                    SizedBox(height: 2.h),
                    Text(
                      '$count active fires · ${app.evacCenters.length} evacuation centers',
                      style: TextStyle(fontSize: 12.sp, color: Fw69Colors.neutralTextMuted),
                    ),
                  ],
                ),
              ),
              _HomeLinkPill(
                label: 'Open map ›',
                onPressed: () => app.goTab(const AppRoute.map()),
              ),
            ],
          ),
          SizedBox(height: 12.h),
          GestureDetector(
            onTap: () => app.goTab(const AppRoute.map()),
            child: ManilaMap(height: 160, incidentMarkers: [for (final incident in app.mapIncidents) if (incident.mapPoint case final point?) (point: point, severity: incident.severity.name, active: incident.status.isActive, responder: false)]),
          ),
        ],
      ),
    );
  }
}

class _ActiveReportCard extends StatelessWidget {
  const _ActiveReportCard({required this.incident, this.guest = false});

  final Incident incident;
  final bool guest;

  @override
  Widget build(BuildContext context) {
    final app = ResidentScope.of(context);
    return Material(
      color: Fw69Colors.neutralSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16.r),
        side: const BorderSide(color: Fw69Colors.neutralActive, width: 2),
      ),
      child: InkWell(
        onTap: () {
          if (guest) {
            app.goTab(const AppRoute.myReport());
          } else {
            app.navigate(AppRoute.detail(incident.id));
          }
        },
        borderRadius: BorderRadius.circular(16.r),
        child: Padding(
          padding: EdgeInsets.all(16.w),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('My active fire report', style: TextStyle(fontSize: 12.sp, color: Fw69Colors.neutralTextMuted)),
              SizedBox(height: 8.h),
              Row(
                children: [
                  Text('#${incident.incidentCode}', style: TextStyle(fontWeight: FontWeight.w700)),
                  SizedBox(width: 8.w),
                  StatusChip(status: incident.status, leading: _statusChipIcon(incident.status)),
                ],
              ),
              SizedBox(height: 8.h),
              Text(incident.addressText, style: TextStyle(color: Fw69Colors.neutralTextMuted)),
              SizedBox(height: 12.h),
              StageStrip(status: incident.status),
              SizedBox(height: 8.h),
              Row(
                children: [
                  Text('View incident updates', style: TextStyle(fontWeight: FontWeight.w600)),
                  const Spacer(),
                  Icon(Icons.chevron_right, size: 22.sp),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Neutral pill link (Magic Pattern home — not primary TextButton).
class _HomeLinkPill extends StatelessWidget {
  const _HomeLinkPill({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Fw69Colors.neutralSurface,
      shape: StadiumBorder(side: const BorderSide(color: Fw69Colors.neutralBorder)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.sp,
              fontWeight: FontWeight.w600,
              color: Fw69Colors.neutralText,
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeListCard extends StatelessWidget {
  const _HomeListCard({required this.onTap, required this.child});

  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: 8.h),
      child: Material(
        color: Fw69Colors.neutralSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16.r),
          side: const BorderSide(color: Fw69Colors.neutralBorder),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16.r),
          child: Padding(
            padding: EdgeInsets.all(16.w),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _AlertRow extends StatelessWidget {
  const _AlertRow({required this.incident});

  final Incident incident;

  @override
  Widget build(BuildContext context) {
    final app = ResidentScope.of(context);
    final icon = _severityLeadingIcon(incident.severity);
    final severityColor = _severityMetaColor(incident.severity);
    final iconBg = _severityIconBackground(incident.severity);

    return _HomeListCard(
      onTap: () => app.navigate(AppRoute.detail(incident.id)),
      child: Row(
        children: [
          Container(
            width: 40.w,
            height: 40.h,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(10.r),
            ),
            child: Icon(icon, color: severityColor, size: 22.sp),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _shortAddress(incident.addressText),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.sp),
                ),
                SizedBox(height: 4.h),
                Text.rich(
                  TextSpan(
                    style: TextStyle(fontSize: 12.sp, color: Fw69Colors.neutralTextMuted),
                    children: [
                      TextSpan(
                        text: incident.severity.label,
                        style: TextStyle(color: severityColor, fontWeight: FontWeight.w600),
                      ),
                      TextSpan(text: ' · ${incident.distanceKm} km · ${incident.reportedAgo}'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: 8.w),
          HomeAlertStatusChip(status: incident.status),
          SizedBox(width: 4.w),
          Icon(Icons.chevron_right, size: 20.sp, color: Fw69Colors.neutralTextMuted),
        ],
      ),
    );
  }
}

class _UpdateCard extends StatelessWidget {
  const _UpdateCard({required this.item});

  final FeedItem item;

  @override
  Widget build(BuildContext context) {
    final app = ResidentScope.of(context);
    final code = _incidentCodeFor(app, item.incidentId);
    final icon = _updateStatusIcon(item.status);

    return _HomeListCard(
      onTap: () => app.navigate(AppRoute.detail(item.incidentId)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40.w,
            height: 40.h,
            decoration: BoxDecoration(
              color: Fw69Colors.neutralBg,
              borderRadius: BorderRadius.circular(10.r),
              border: Border.all(color: Fw69Colors.neutralBorder),
            ),
            child: Icon(icon, color: Fw69Colors.neutralText, size: 20.sp),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        _updateHeadline(item.status),
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.sp),
                      ),
                    ),
                    Text(
                      item.timeLabel,
                      style: TextStyle(fontSize: 12.sp, color: Fw69Colors.neutralTextMuted),
                    ),
                  ],
                ),
                SizedBox(height: 4.h),
                Text(
                  item.text,
                  style: TextStyle(fontSize: 13.sp, color: Fw69Colors.neutralTextMuted, height: 1.35),
                ),
                SizedBox(height: 6.h),
                Text(
                  '#$code',
                  style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w600, color: Fw69Colors.neutralText),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String _shortAddress(String address) {
  final comma = address.indexOf(',');
  if (comma > 0 && comma <= 32) return address.substring(0, comma).trim();
  if (address.length <= 34) return address;
  return '${address.substring(0, 31)}…';
}

String _incidentCodeFor(ResidentAppState app, String id) {
  for (final i in app.activeNearby) {
    if (i.id == id) return i.incidentCode;
  }
  for (final i in app.myReports) {
    if (i.id == id) return i.incidentCode;
  }
  return 'FW69-????';
}

Color _severityIconBackground(Severity severity) {
  return switch (severity) {
    Severity.critical => Fw69Colors.alertCriticalBg,
    Severity.high => Fw69Colors.alertHighBg,
    Severity.medium => Fw69Colors.alertMediumBg,
    Severity.low => Fw69Colors.alertLowBg,
  };
}

Color _severityMetaColor(Severity severity) {
  return switch (severity) {
    Severity.critical => Fw69Colors.alertCriticalText,
    Severity.high => Fw69Colors.alertHighText,
    Severity.medium => Fw69Colors.alertMediumText,
    Severity.low => Fw69Colors.alertLowText,
  };
}

IconData _severityLeadingIcon(Severity severity) {
  return switch (severity) {
    Severity.critical => Icons.local_fire_department,
    Severity.high => Icons.warning_amber_rounded,
    Severity.medium => Icons.info_outline,
    Severity.low => Icons.info_outline,
  };
}

IconData _statusChipIcon(IncidentStatus status) {
  return switch (status) {
    IncidentStatus.submitted || IncidentStatus.underReview => Icons.schedule,
    IncidentStatus.verified => Icons.verified_outlined,
    IncidentStatus.dispatched => Icons.local_shipping_outlined,
    IncidentStatus.responding => Icons.directions_car_filled_outlined,
    IncidentStatus.onScene => Icons.place_outlined,
    IncidentStatus.contained => Icons.shield_outlined,
    IncidentStatus.resolved || IncidentStatus.closed => Icons.check_circle_outline,
  };
}

IconData _updateStatusIcon(IncidentStatus status) {
  return switch (status) {
    IncidentStatus.responding => Icons.directions_car_filled_outlined,
    IncidentStatus.onScene => Icons.place_outlined,
    IncidentStatus.verified => Icons.verified_outlined,
    IncidentStatus.dispatched => Icons.local_shipping_outlined,
    _ => Icons.local_fire_department_outlined,
  };
}

String _updateHeadline(IncidentStatus status) {
  return switch (status) {
    IncidentStatus.responding => 'Team en route',
    IncidentStatus.onScene => 'On scene',
    IncidentStatus.verified => 'Incident verified',
    IncidentStatus.dispatched => 'Team dispatched',
    _ => status.label,
  };
}
