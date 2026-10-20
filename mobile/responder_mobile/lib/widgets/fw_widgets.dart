import 'package:flutter/material.dart';

import '../fw_screen.dart';


import '../constants.dart';
import '../models/models.dart';

String shortAddress(String full) {
  final i = full.indexOf(',');
  return i > 0 ? full.substring(0, i) : full;
}

/// Layer B: no `url_launcher`; shows dial intent in a snackbar.
void mockTelCall(BuildContext context, String phone) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text('Call (mock): $phone')),
  );
}

class SeverityChip extends StatelessWidget {
  const SeverityChip({super.key, required this.severity, this.onDark = false});

  final Severity severity;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final level = switch (severity) {
      Severity.critical => 4,
      Severity.high => 3,
      Severity.medium => 2,
      Severity.low => 1,
    };
    final (bg, border, fg) = switch (severity) {
      Severity.critical when onDark => (
          Fw69Colors.primary,
          Fw69Colors.primary,
          Fw69Colors.neutralOnDark,
        ),
      Severity.critical => (
          Fw69Colors.alertCriticalBg,
          Fw69Colors.alertCriticalBorder,
          Fw69Colors.alertCriticalText,
        ),
      Severity.high => (Fw69Colors.alertHighBg, Fw69Colors.alertHighBorder, Fw69Colors.alertHighText),
      Severity.medium => (
          Fw69Colors.alertMediumBg,
          Fw69Colors.alertMediumBorder,
          Fw69Colors.alertMediumText,
        ),
      Severity.low => (Fw69Colors.alertLowBg, Fw69Colors.alertLowBorder, Fw69Colors.alertLowText),
    };
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: bg,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(6.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            severity == Severity.critical ? Icons.emergency_outlined : Icons.local_fire_department_outlined,
            size: 14,
            color: fg,
          ),
          SizedBox(width: 4.w),
          Text(severity.label, style: TextStyle(color: fg, fontSize: 12.sp, fontWeight: FontWeight.w600)),
          SizedBox(width: 6.w),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List.generate(4, (i) {
              return Container(
                margin: EdgeInsets.only(left: 1.5.w),
                width: 3,
                height: 5.0 + i * 2,
                decoration: BoxDecoration(
                  color: fg.withValues(alpha: i < level ? 1 : 0.25),
                  borderRadius: BorderRadius.circular(1.r),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

class LiveChip extends StatelessWidget {
  const LiveChip({super.key, this.onDark = false});

  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final fg = onDark ? const Color(0xFFE2E8F0) : Fw69Colors.neutralTextMuted;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 6.h),
      decoration: BoxDecoration(
        color: onDark ? Colors.white.withValues(alpha: 0.08) : Fw69Colors.neutralSurface,
        borderRadius: BorderRadius.circular(6.r),
        border: Border.all(color: onDark ? Colors.white.withValues(alpha: 0.15) : Fw69Colors.neutralBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(color: Fw69Colors.primary, shape: BoxShape.circle),
          ),
          SizedBox(width: 6.w),
          Text(
            'LIVE',
            style: TextStyle(color: fg, fontSize: 11.sp, fontWeight: FontWeight.w600, letterSpacing: 0.4),
          ),
        ],
      ),
    );
  }
}

class GpsChip extends StatelessWidget {
  const GpsChip({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 6.h),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(6.r),
        border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.signal_cellular_alt, size: 12, color: Color(0xFF6EE7B7)),
          SizedBox(width: 6.w),
          Text(
            'GPS ON',
            style: TextStyle(color: Color(0xFF6EE7B7), fontSize: 11.sp, fontWeight: FontWeight.w600, letterSpacing: 0.4),
          ),
        ],
      ),
    );
  }
}

class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status});

  final IncidentStatus status;

  @override
  Widget build(BuildContext context) {
    final icon = switch (status) {
      IncidentStatus.dispatched => Icons.cell_tower_outlined,
      IncidentStatus.responding => Icons.local_shipping_outlined,
      IncidentStatus.onScene => Icons.location_on_outlined,
      IncidentStatus.contained => Icons.shield_outlined,
      IncidentStatus.resolved || IncidentStatus.closed => Icons.check_circle_outline,
      _ => Icons.campaign_outlined,
    };
    final (bg, border, fg) = switch (status) {
      IncidentStatus.dispatched => (
          Fw69Colors.teamDispatchedBg,
          Fw69Colors.teamDispatchedBorder,
          Fw69Colors.teamDispatchedText,
        ),
      IncidentStatus.responding => (
          Fw69Colors.teamEnRouteBg,
          Fw69Colors.teamEnRouteBorder,
          Fw69Colors.teamEnRouteText,
        ),
      IncidentStatus.onScene => (
          Fw69Colors.teamOnSceneBg,
          Fw69Colors.teamOnSceneBorder,
          Fw69Colors.teamOnSceneText,
        ),
      IncidentStatus.contained => (
          Fw69Colors.teamAvailableBg,
          Fw69Colors.teamAvailableBorder,
          Fw69Colors.teamAvailableText,
        ),
      _ => (Fw69Colors.neutralSurface, Fw69Colors.neutralBorder, Fw69Colors.neutralText),
    };
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: bg,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(6.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          SizedBox(width: 4.w),
          Text(status.label, style: TextStyle(color: fg, fontSize: 12.sp, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class MemberStatusChip extends StatelessWidget {
  const MemberStatusChip({super.key, required this.status});

  final MemberStatus status;

  @override
  Widget build(BuildContext context) {
    final (bg, border, fg) = switch (status) {
      MemberStatus.available => (
          Fw69Colors.teamAvailableBg,
          Fw69Colors.teamAvailableBorder,
          Fw69Colors.teamAvailableText,
        ),
      MemberStatus.dispatched => (
          Fw69Colors.teamDispatchedBg,
          Fw69Colors.teamDispatchedBorder,
          Fw69Colors.teamDispatchedText,
        ),
      MemberStatus.responding => (
          Fw69Colors.teamEnRouteBg,
          Fw69Colors.teamEnRouteBorder,
          Fw69Colors.teamEnRouteText,
        ),
      MemberStatus.onScene => (
          Fw69Colors.teamOnSceneBg,
          Fw69Colors.teamOnSceneBorder,
          Fw69Colors.teamOnSceneText,
        ),
      MemberStatus.unavailable => (
          Fw69Colors.teamUnavailableBg,
          Fw69Colors.teamUnavailableBorder,
          Fw69Colors.teamUnavailableText,
        ),
    };
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: bg,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(6.r),
      ),
      child: Text(
        status.label,
        style: TextStyle(color: fg, fontSize: 12.sp, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// Matches `client` IncidentMap — no simulated map tiles or legend.
class MapPlaceholder extends StatelessWidget {
  const MapPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Fw69Colors.neutralBg,
        border: Border.all(color: Fw69Colors.neutralBorder),
      ),
      child: Center(
        child: Text(
          'Map coming soon',
          style: TextStyle(
            fontSize: 14.sp,
            fontWeight: FontWeight.w500,
            color: Fw69Colors.neutralTextMuted,
          ),
        ),
      ),
    );
  }
}

class VideoPlaceholder extends StatelessWidget {
  const VideoPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: Container(
        color: Fw69Colors.neutralText,
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.videocam_off_outlined, color: Colors.white70),
            SizedBox(height: 8.h),
            Text(
              'Authorized video coming soon',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

class IncidentCard extends StatelessWidget {
  const IncidentCard({super.key, required this.incident, required this.onOpen});

  final AssignedIncident incident;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final critical = incident.severity == Severity.critical && !incident.status.isComplete;
    return Material(
      color: Fw69Colors.neutralSurface,
      borderRadius: BorderRadius.circular(16.r),
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(16.r),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(
              color: critical ? Fw69Colors.alertCriticalBorder : Fw69Colors.neutralBorder,
            ),
          ),
          padding: EdgeInsets.all(16.w),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  SeverityChip(severity: incident.severity),
                  SizedBox(width: 8.w),
                  Text(incident.incidentCode, style: TextStyle(fontSize: 12.sp, color: Fw69Colors.neutralTextMuted)),
                  const Spacer(),
                  const Icon(Icons.schedule, size: 12, color: Fw69Colors.neutralTextMuted),
                  SizedBox(width: 4.w),
                  Text(incident.reportedAtLabel, style: TextStyle(fontSize: 12.sp, color: Fw69Colors.neutralTextMuted)),
                ],
              ),
              SizedBox(height: 8.h),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          shortAddress(incident.addressText),
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16.sp, color: Fw69Colors.neutralText),
                        ),
                        Text(
                          '${incident.landmark} · ${incident.reportedAgo}',
                          style: TextStyle(fontSize: 12.sp, color: Fw69Colors.neutralTextMuted),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: Fw69Colors.neutralBorder),
                ],
              ),
              SizedBox(height: 10.h),
              Wrap(
                spacing: 10,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  StatusChip(status: incident.status),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.location_on_outlined, size: 14, color: Fw69Colors.neutralTextMuted),
                      SizedBox(width: 4.w),
                      Text('${incident.distanceKm} km', style: TextStyle(fontSize: 12.sp)),
                    ],
                  ),
                  if (incident.etaMin > 0 && !incident.status.isComplete)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.timer_outlined, size: 14, color: Fw69Colors.neutralTextMuted),
                        SizedBox(width: 4.w),
                        Text(
                          'ETA ${incident.etaMin} min',
                          style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w600, color: Fw69Colors.neutralText),
                        ),
                      ],
                    ),
                ],
              ),
              SizedBox(height: 8.h),
              Row(
                children: [
                  const Icon(Icons.local_shipping_outlined, size: 14, color: Fw69Colors.neutralTextMuted),
                  SizedBox(width: 4.w),
                  Text(incident.teamName, style: TextStyle(fontSize: 12.sp, color: Fw69Colors.neutralTextMuted)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
