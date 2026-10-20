import 'package:flutter/material.dart';

import '../fw_screen.dart';


import '../constants.dart';
import '../models/models.dart';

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
  const StatusChip({super.key, required this.status});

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
      child: Text(
        status.label,
        style: TextStyle(
          color: fg,
          fontSize: 12.sp,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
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

class MapPlaceholder extends StatelessWidget {
  const MapPlaceholder({super.key, this.height = 180, this.showLegend = true});

  final double height;
  final bool showLegend;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: height,
          decoration: BoxDecoration(
            color: Fw69Colors.neutralBg,
            border: Border.all(color: Fw69Colors.neutralBorder),
            borderRadius: BorderRadius.circular(12.r),
          ),
          alignment: Alignment.center,
          child: Text(
            'Map coming soon',
            style: TextStyle(color: Fw69Colors.neutralTextMuted, fontWeight: FontWeight.w600),
          ),
        ),
        if (showLegend) ...[
          SizedBox(height: 8.h),
          Wrap(
            spacing: 16,
            runSpacing: 4,
            children: const [
              _LegendDot(label: 'Active fire', color: Fw69Colors.alertCriticalText),
              _LegendDot(label: 'Evacuation center', color: Fw69Colors.neutralTextMuted),
              _LegendDot(label: 'You', color: Fw69Colors.primary),
            ],
          ),
        ],
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 8.w, height: 8.h, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        SizedBox(width: 6.w),
        Text(label, style: TextStyle(fontSize: 12.sp, color: Fw69Colors.neutralTextMuted)),
      ],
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
                width: 56,
                height: 56,
                decoration: const BoxDecoration(color: Fw69Colors.neutralOnDark, shape: BoxShape.circle),
                child: const Icon(Icons.videocam, color: Fw69Colors.primary),
              ),
              SizedBox(width: 16.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('For fire incidents only', style: TextStyle(color: Fw69Colors.neutralOnDark, fontSize: 12.sp)),
                    Text(
                      'Report Fire · SOS',
                      style: TextStyle(color: Fw69Colors.neutralOnDark, fontSize: 22.sp, fontWeight: FontWeight.w800),
                    ),
                    Text(
                      'Starts a mock SOS report. Live video comes later.',
                      style: TextStyle(color: Fw69Colors.neutralOnDark, fontSize: 13.sp),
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
