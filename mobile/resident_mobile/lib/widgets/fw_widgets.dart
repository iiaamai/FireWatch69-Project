import 'package:flutter/material.dart';

import '../fw_screen.dart';


import '../constants.dart';
import '../models/models.dart';

/// Light pill with severity accent for the dark incident status hero.
class HeroSeverityChip extends StatelessWidget {
  const HeroSeverityChip({super.key, required this.severity});

  final Severity severity;

  @override
  Widget build(BuildContext context) {
    final (border, fg) = switch (severity) {
      Severity.critical => (Fw69Colors.alertCriticalBorder, Fw69Colors.alertCriticalText),
      Severity.high => (Fw69Colors.alertHighBorder, Fw69Colors.alertHighText),
      Severity.medium => (Fw69Colors.alertMediumBorder, Fw69Colors.alertMediumText),
      Severity.low => (Fw69Colors.alertLowBorder, Fw69Colors.alertLowText),
    };
    final icon = switch (severity) {
      Severity.critical => Icons.local_fire_department,
      Severity.high => Icons.warning_amber_rounded,
      Severity.medium => Icons.info_outline,
      Severity.low => Icons.info_outline,
    };
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
      decoration: BoxDecoration(
        color: Fw69Colors.neutralSurface,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14.sp, color: fg),
          SizedBox(width: 4.w),
          Text(
            severity.label,
            style: TextStyle(color: fg, fontSize: 12.sp, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

/// Status chip on the incident detail response-team card (home labels + team colors).
class IncidentTeamStatusChip extends StatelessWidget {
  const IncidentTeamStatusChip({super.key, required this.status});

  final IncidentStatus status;

  @override
  Widget build(BuildContext context) {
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
      _ => (
          Fw69Colors.teamDispatchedBg,
          Fw69Colors.teamDispatchedBorder,
          Fw69Colors.teamDispatchedText,
        ),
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
          Icon(homeAlertStatusIcon(status), size: 14.sp, color: fg),
          SizedBox(width: 4.w),
          Text(
            homeStatusLabel(status),
            style: TextStyle(color: fg, fontSize: 12.sp, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class SeverityChip extends StatelessWidget {
  const SeverityChip({super.key, required this.severity});

  final Severity severity;

  @override
  Widget build(BuildContext context) {
    final (bg, border, fg) = switch (severity) {
      Severity.critical => (
          Fw69Colors.alertCriticalBg,
          Fw69Colors.alertCriticalBorder,
          Fw69Colors.alertCriticalText,
        ),
      Severity.high => (
          Fw69Colors.alertHighBg,
          Fw69Colors.alertHighBorder,
          Fw69Colors.alertHighText,
        ),
      Severity.medium => (
          Fw69Colors.alertMediumBg,
          Fw69Colors.alertMediumBorder,
          Fw69Colors.alertMediumText,
        ),
      Severity.low => (
          Fw69Colors.alertLowBg,
          Fw69Colors.alertLowBorder,
          Fw69Colors.alertLowText,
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
        severity.label,
        style: TextStyle(color: fg, fontSize: 12.sp, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status, this.leading});

  final IncidentStatus status;
  final IconData? leading;

  @override
  Widget build(BuildContext context) {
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
      _ => (
          Fw69Colors.neutralSurface,
          Fw69Colors.neutralBorder,
          Fw69Colors.neutralText,
        ),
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
          if (leading != null) ...[
            Icon(leading, size: 14.sp, color: fg),
            SizedBox(width: 4.w),
          ],
          Text(
            status.label,
            style: TextStyle(
              color: fg,
              fontSize: 12.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Operational status chip (home, alerts, info card) — same styling as incident detail team chip.
class HomeAlertStatusChip extends StatelessWidget {
  const HomeAlertStatusChip({super.key, required this.status});

  final IncidentStatus status;

  @override
  Widget build(BuildContext context) {
    return IncidentTeamStatusChip(status: status);
  }
}

IconData homeAlertStatusIcon(IncidentStatus status) {
  return switch (status) {
    IncidentStatus.verified => Icons.verified_outlined,
    IncidentStatus.responding => Icons.fire_truck_outlined,
    IncidentStatus.onScene => Icons.place_outlined,
    IncidentStatus.dispatched => Icons.local_shipping_outlined,
    IncidentStatus.submitted || IncidentStatus.underReview => Icons.schedule,
    _ => Icons.info_outline,
  };
}

String homeStatusLabel(IncidentStatus status) {
  return switch (status) {
    IncidentStatus.submitted => 'Submitted',
    IncidentStatus.underReview => 'Under Review',
    IncidentStatus.verified => 'Verified',
    IncidentStatus.dispatched => 'Dispatched',
    IncidentStatus.responding => 'En Route',
    IncidentStatus.onScene => 'On Scene',
    IncidentStatus.contained => 'Contained',
    IncidentStatus.resolved => 'Resolved',
    IncidentStatus.closed => 'Closed',
  };
}

/// My Reports list: green for finished incidents, blue home chip while active.
class MyReportStatusChip extends StatelessWidget {
  const MyReportStatusChip({super.key, required this.status});

  final IncidentStatus status;

  @override
  Widget build(BuildContext context) {
    if (status == IncidentStatus.resolved || status == IncidentStatus.closed) {
      final label = status == IncidentStatus.closed ? 'Closed' : 'Resolved';
      return Container(
        padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
        decoration: BoxDecoration(
          color: Fw69Colors.teamAvailableBg,
          border: Border.all(color: Fw69Colors.teamAvailableBorder),
          borderRadius: BorderRadius.circular(6.r),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check_circle_outline, size: 14.sp, color: Fw69Colors.teamAvailableText),
            SizedBox(width: 4.w),
            Text(
              label,
              style: TextStyle(
                color: Fw69Colors.teamAvailableText,
                fontSize: 12.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }
    return HomeAlertStatusChip(status: status);
  }
}

class StageStrip extends StatelessWidget {
  const StageStrip({super.key, required this.status, this.dark = false});

  final IncidentStatus status;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final idx = status.stageIndex;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: List.generate(incidentStages.length, (i) {
            Color color;
            if (i < idx || status == IncidentStatus.resolved || status == IncidentStatus.closed) {
              color = dark ? Fw69Colors.neutralOnDark : Fw69Colors.neutralActive;
            } else if (i == idx) {
              color = Fw69Colors.primary;
            } else {
              color = dark ? Fw69Colors.neutralOnDark.withValues(alpha: 0.2) : Fw69Colors.neutralBorder;
            }
            return Expanded(
              child: Container(
                height: 6,
                margin: EdgeInsets.only(right: i == incidentStages.length - 1 ? 0 : 4),
                decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(99.r)),
              ),
            );
          }),
        ),
        SizedBox(height: 6.h),
        Text(
          '${idx + 1}/7 · ${status.label}',
          style: TextStyle(
            fontSize: 11.sp,
            color: dark ? Fw69Colors.neutralOnDark.withValues(alpha: 0.7) : Fw69Colors.neutralTextMuted,
          ),
        ),
      ],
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
  const VideoPlaceholder({super.key, this.label = 'Video coming soon'});

  final String label;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: Container(
        decoration: BoxDecoration(
          color: Fw69Colors.neutralBg,
          borderRadius: BorderRadius.circular(12.r),
          border: Border.all(color: Fw69Colors.neutralBorder),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(color: Fw69Colors.neutralTextMuted, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

class SosButton extends StatelessWidget {
  const SosButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Fw69Colors.primary,
      borderRadius: BorderRadius.circular(24.r),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(24.r),
        child: Padding(
          padding: EdgeInsets.all(20.w),
          child: Row(
            children: [
              Container(
                width: 56.w,
                height: 56.h,
                decoration: const BoxDecoration(color: Fw69Colors.neutralOnDark, shape: BoxShape.circle),
                child: Icon(Icons.videocam, color: Fw69Colors.primary, size: 28.sp),
              ),
              SizedBox(width: 16.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('For fire incidents only', style: TextStyle(color: Fw69Colors.neutralOnDark, fontSize: 12.sp)),
                    Text(
                      'Report Fire • SOS',
                      style: TextStyle(color: Fw69Colors.neutralOnDark, fontSize: 22.sp, fontWeight: FontWeight.w800),
                    ),
                    Text(
                      'Starts live video and alerts responders right away',
                      style: TextStyle(
                        color: Fw69Colors.neutralOnDark.withValues(alpha: 0.9),
                        fontSize: 13.sp,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ScreenHeader extends StatelessWidget {
  const ScreenHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.onBack,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Fw69Colors.neutralBg.withValues(alpha: 0.95),
      child: Padding(
        padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 12.h),
        child: Row(
          children: [
            if (onBack != null)
              IconButton(
                onPressed: onBack,
                icon: const Icon(Icons.arrow_back),
                style: IconButton.styleFrom(
                  backgroundColor: Fw69Colors.neutralSurface,
                  side: const BorderSide(color: Fw69Colors.neutralBorder),
                ),
              ),
            if (onBack != null) SizedBox(width: 8.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold)),
                  if (subtitle != null)
                    Text(subtitle!, style: TextStyle(fontSize: 12.sp, color: Fw69Colors.neutralTextMuted)),
                ],
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}
