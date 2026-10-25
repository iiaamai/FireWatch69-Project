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

/// Gray track + white selected segment (Incidents buckets, Alerts filters).
class Fw69SegmentedTrack extends StatelessWidget {
  const Fw69SegmentedTrack({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(4.w),
      decoration: BoxDecoration(
        color: const Color(0xFFE5E7EB),
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Row(children: children),
    );
  }
}

class Fw69SegmentedTab extends StatelessWidget {
  const Fw69SegmentedTab({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.count,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final int? count;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: selected ? Fw69Colors.neutralSurface : Colors.transparent,
        borderRadius: BorderRadius.circular(8.r),
        elevation: selected ? 1 : 0,
        shadowColor: Colors.black26,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8.r),
          child: SizedBox(
            height: 40,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w600,
                      color: selected ? Fw69Colors.neutralText : Fw69Colors.neutralTextMuted,
                    ),
                  ),
                ),
                if (count != null) ...[
                  SizedBox(width: 4.w),
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 5.w, vertical: 1.h),
                    decoration: BoxDecoration(
                      color: selected ? Fw69Colors.neutralText : const Color(0xFFD1D5DB),
                      borderRadius: BorderRadius.circular(4.r),
                    ),
                    child: Text(
                      '$count',
                      style: TextStyle(
                        fontSize: 11.sp,
                        fontWeight: FontWeight.w700,
                        color: selected ? Colors.white : Fw69Colors.neutralTextMuted,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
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

/// Map tile + optional legend (matches client “Map coming soon”; no fake tiles).
class MapPlaceholder extends StatelessWidget {
  const MapPlaceholder({
    super.key,
    this.height = 160,
    this.showLegend = true,
    this.fullBleed = false,
  });

  final double height;
  final bool showLegend;
  final bool fullBleed;

  @override
  Widget build(BuildContext context) {
    if (fullBleed) {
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: height.h,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Fw69Colors.neutralBg,
              border: Border.all(color: Fw69Colors.neutralBorder),
              borderRadius: BorderRadius.circular(12.r),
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
          ),
        ),
        if (showLegend) ...[
          SizedBox(height: 8.h),
          Wrap(
            spacing: 16.w,
            runSpacing: 4.h,
            children: [
              _LegendItem(
                label: 'Active fire',
                leading: Icon(Icons.local_fire_department, size: 14.sp, color: const Color(0xFFCA8A04)),
              ),
              _LegendItem(
                label: 'Evacuation center',
                leading: Icon(Icons.holiday_village_outlined, size: 14.sp, color: const Color(0xFF16A34A)),
              ),
              _LegendItem(
                label: 'You',
                leading: const _LegendYouDot(),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.label, required this.leading});

  final String label;
  final Widget leading;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        leading,
        SizedBox(width: 6.w),
        Text(label, style: TextStyle(fontSize: 12.sp, color: Fw69Colors.neutralTextMuted)),
      ],
    );
  }
}

class _LegendYouDot extends StatelessWidget {
  const _LegendYouDot();

  static const _blue = Color(0xFF2563EB);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 10.w,
      height: 10.h,
      decoration: const BoxDecoration(color: _blue, shape: BoxShape.circle),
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

/// Active reinforcement request (matches resident incident detail peach block).
class ReinforcementPeachCard extends StatelessWidget {
  const ReinforcementPeachCard({super.key, required this.reinforcement});

  final Reinforcement reinforcement;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Fw69Colors.alertHighBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16.r),
        side: const BorderSide(color: Fw69Colors.alertHighBorder),
      ),
      child: Padding(
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.group_outlined, size: 20.sp, color: Fw69Colors.alertHighText),
                SizedBox(width: 8.w),
                Expanded(
                  child: Text(
                    'Additional Response Team Requested',
                    style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w800, color: Fw69Colors.alertHighText),
                  ),
                ),
              ],
            ),
            SizedBox(height: 14.h),
            Row(
              children: [
                Expanded(child: _ReinforcementMetric(label: 'Type', value: reinforcement.type)),
                Expanded(child: _ReinforcementMetric(label: 'Personnel', value: '${reinforcement.personnel}')),
                Expanded(child: _ReinforcementMetric(label: 'Status', value: reinforcement.status)),
              ],
            ),
            SizedBox(height: 12.h),
            Text(
              reinforcement.reason,
              style: TextStyle(fontSize: 12.sp, color: Fw69Colors.neutralTextMuted, height: 1.35),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReinforcementMetric extends StatelessWidget {
  const _ReinforcementMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 11.sp, color: Fw69Colors.neutralTextMuted)),
        SizedBox(height: 4.h),
        Text(value, style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w800)),
      ],
    );
  }
}

class IncidentCard extends StatelessWidget {
  const IncidentCard({super.key, required this.incident, required this.onOpen});

  final AssignedIncident incident;
  final VoidCallback onOpen;

  Color _accentColor(Severity severity) {
    return switch (severity) {
      Severity.critical => Fw69Colors.alertCriticalBorder,
      Severity.high => Fw69Colors.alertHighBorder,
      Severity.medium => Fw69Colors.alertMediumBorder,
      Severity.low => Fw69Colors.alertLowBorder,
    };
  }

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
          clipBehavior: Clip.antiAlias,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  width: 4.w,
                  color: _accentColor(incident.severity),
                ),
                Expanded(
                  child: Padding(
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}
