import 'package:flutter/material.dart';

import '../app.dart';
import '../constants.dart';
import '../fw_screen.dart';
import '../models/models.dart';
import '../widgets/fw_widgets.dart';

const _detailAutoUpdateLabel = 'Auto-updating · 5s ago';

class IncidentDetailScreen extends StatelessWidget {
  const IncidentDetailScreen({super.key});

  static TextStyle get _sectionLabel => TextStyle(
        fontSize: 11.sp,
        letterSpacing: 0.6,
        fontWeight: FontWeight.w600,
        color: Fw69Colors.neutralTextMuted,
      );

  @override
  Widget build(BuildContext context) {
    final state = ResponderScope.of(context);
    final incident = state.detailIncident;
    if (incident == null) return const SizedBox.shrink();
    final reinforcement = state.reinforcements[incident.id];

    return Material(
      color: Fw69Colors.neutralBg,
      child: Scaffold(
        backgroundColor: Fw69Colors.neutralBg,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _IncidentDetailHeader(
              incident: incident,
              onBack: state.closeIncident,
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 120.h),
                children: [
                  _StatusStepper(status: incident.status),
                  SizedBox(height: 16.h),
                  _MapStatsCard(incident: incident, onOpenNavigation: () => state.startNavigation(incident.id)),
                  SizedBox(height: 16.h),
                  _SummaryCard(incident: incident),
                  if (incident.hasVideo) ...[
                    SizedBox(height: 20.h),
                    Text('LIVE VIDEO & INCIDENT MEDIA', style: _sectionLabel),
                    SizedBox(height: 8.h),
                    _LiveMediaCard(incident: incident),
                  ],
                  SizedBox(height: 20.h),
                  Text('INCIDENT UPDATES', style: _sectionLabel),
                  SizedBox(height: 8.h),
                  _UpdatesSection(updates: incident.updates),
                  SizedBox(height: 12.h),
                  Text('REINFORCEMENT STATUS', style: _sectionLabel),
                  SizedBox(height: 8.h),
                  _ReinforcementCard(
                    reinforcement: reinforcement,
                    onRequest: reinforcement == null && !incident.status.isComplete
                        ? () => _requestReinforcement(context, incident.id)
                        : null,
                  ),
                  SizedBox(height: 20.h),
                  Text('LOGISTICS TIMELINE', style: _sectionLabel),
                  SizedBox(height: 8.h),
                  _TimelineCard(incident: incident),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: _DetailActionBar(
          incident: incident,
          onNavigate: () => state.startNavigation(incident.id),
          onMarkOnScene: () => _confirmStatus(
            context,
            'Mark on scene?',
            'Location is not verified automatically. Command will be notified when you confirm.',
            () async => state.setIncidentStatus(incident.id, IncidentStatus.onScene, 'Manual confirmation'),
          ),
          onReinforce: () => _requestReinforcement(context, incident.id),
          onMarkContained: () => _confirmStatus(
            context,
            'Mark fire contained?',
            'Confirm to update the incident status.',
            () async => state.setIncidentStatus(incident.id, IncidentStatus.contained),
          ),
          onMarkResolved: () => _confirmStatus(
            context,
            'Mark resolved?',
            'This will mark the incident resolved and notify command.',
            () async => state.setIncidentStatus(incident.id, IncidentStatus.resolved),
          ),
        ),
      ),
    );
  }

  static Future<void> _confirmStatus(
    BuildContext context,
    String title,
    String body,
    Future<void> Function() onOk,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Confirm')),
        ],
      ),
    );
    if (ok == true && context.mounted) await onOk();
  }

  static Future<void> _requestReinforcement(BuildContext context, String id) async {
    final state = ResponderScope.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Request reinforcements'),
        content: const Text('Request additional personnel or resources for this incident?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Send')),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await state.requestReinforcement(
        id,
        const Reinforcement(status: 'Requested', type: 'Additional personnel', reason: 'Fire spreading', personnel: 4),
        notes: 'Additional personnel requested from mobile.',
      );
    }
  }
}

class _IncidentDetailHeader extends StatelessWidget {
  const _IncidentDetailHeader({required this.incident, required this.onBack});

  final AssignedIncident incident;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Fw69Colors.neutralBg,
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: fw69AppBarHeight,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Padding(
                    padding: EdgeInsets.only(left: 8.w),
                    child: Material(
                      color: Fw69Colors.neutralSurface,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.r),
                        side: const BorderSide(color: Fw69Colors.neutralBorder),
                      ),
                      child: InkWell(
                        onTap: onBack,
                        borderRadius: BorderRadius.circular(12.r),
                        child: const SizedBox(
                          width: 48,
                          height: 48,
                          child: Center(
                            child: Icon(Icons.arrow_back, size: 22, color: Fw69Colors.neutralText),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          incident.incidentCode,
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: Fw69Colors.neutralText,
                                height: 1.1,
                              ),
                          textAlign: TextAlign.center,
                        ),
                        SizedBox(height: 2.h),
                        Text(
                          _detailAutoUpdateLabel,
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                letterSpacing: 0.2,
                                fontWeight: FontWeight.w500,
                                color: Fw69Colors.neutralTextMuted,
                              ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.only(right: 12.w),
                    child: SeverityChip(severity: incident.severity),
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 12.h),
              child: _DetailMeta(incident: incident),
            ),
            const Divider(height: 1, thickness: 1, color: Fw69Colors.neutralBorder),
          ],
        ),
      ),
    );
  }
}

class _DetailMeta extends StatelessWidget {
  const _DetailMeta({required this.incident});

  final AssignedIncident incident;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          shortAddress(incident.addressText),
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 22.sp, height: 1.15, color: Fw69Colors.neutralText),
        ),
        SizedBox(height: 10.h),
        Wrap(
          spacing: 8.w,
          runSpacing: 6.h,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            StatusChip(status: incident.status),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.location_on_outlined, size: 14.sp, color: Fw69Colors.neutralTextMuted),
                SizedBox(width: 4.w),
                Text(
                  '${incident.distanceKm} km away',
                  style: TextStyle(fontSize: 12.sp, color: Fw69Colors.neutralTextMuted),
                ),
              ],
            ),
          ],
        ),
        SizedBox(height: 6.h),
        Row(
          children: [
            Icon(Icons.schedule, size: 14.sp, color: Fw69Colors.neutralTextMuted),
            SizedBox(width: 4.w),
            Text(
              'Reported ${incident.reportedAtLabel} · ${incident.reportedAgo}',
              style: TextStyle(fontSize: 12.sp, color: Fw69Colors.neutralTextMuted),
            ),
          ],
        ),
      ],
    );
  }
}

class _StatusStepper extends StatelessWidget {
  const _StatusStepper({required this.status});

  final IncidentStatus status;

  int _activeIndex() {
    if (status.isComplete || status.isOnSceneBucket) return 3;
    if (status == IncidentStatus.responding) return 2;
    if (status.index >= IncidentStatus.dispatched.index) return 1;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    const steps = ['Verified', 'Dispatched', 'En route'];
    final active = _activeIndex();
    return Row(
      children: [
        for (var i = 0; i < steps.length; i++) ...[
          Expanded(
            child: _StepChip(
              label: steps[i],
              index: i,
              active: active < 3 && i == active,
              done: active >= 3 || i < active,
            ),
          ),
          if (i < steps.length - 1) SizedBox(width: 6.w),
        ],
      ],
    );
  }
}

class _StepChip extends StatelessWidget {
  const _StepChip({required this.label, required this.index, required this.active, required this.done});

  final String label;
  final int index;
  final bool active;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final bg = active ? Fw69Colors.neutralText : Fw69Colors.neutralSurface;
    final fg = active ? Colors.white : Fw69Colors.neutralTextMuted;
    final border = active ? Fw69Colors.neutralText : Fw69Colors.neutralBorder;
    final icon = switch (index) {
      0 => Icons.check_circle_outline,
      1 => Icons.cell_tower_outlined,
      _ => Icons.local_shipping_outlined,
    };
    return Container(
      padding: EdgeInsets.symmetric(vertical: 10.h, horizontal: 6.w),
      decoration: BoxDecoration(
        color: done && !active ? Fw69Colors.teamAvailableBg : bg,
        border: Border.all(color: border, style: active || done ? BorderStyle.solid : BorderStyle.solid),
        borderRadius: BorderRadius.circular(10.r),
      ),
      child: Column(
        children: [
          Icon(icon, size: 16.sp, color: done && !active ? Fw69Colors.teamAvailableText : fg),
          SizedBox(height: 4.h),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 10.sp, fontWeight: FontWeight.w600, color: done && !active ? Fw69Colors.teamAvailableText : fg),
          ),
        ],
      ),
    );
  }
}

class _MapStatsCard extends StatelessWidget {
  const _MapStatsCard({required this.incident, required this.onOpenNavigation});

  final AssignedIncident incident;
  final VoidCallback onOpenNavigation;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          SizedBox(
            height: 160.h,
            child: Stack(
              fit: StackFit.expand,
              children: [
                const MapPlaceholder(fullBleed: true, showLegend: false),
                Positioned(
                  top: 10.h,
                  left: 10.w,
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                    decoration: BoxDecoration(
                      color: Fw69Colors.neutralSurface,
                      borderRadius: BorderRadius.circular(6.r),
                      border: Border.all(color: Fw69Colors.neutralBorder),
                    ),
                    child: Text(
                      'OUTSIDE INCIDENT AREA',
                      style: TextStyle(fontSize: 9.sp, fontWeight: FontWeight.w700, letterSpacing: 0.4),
                    ),
                  ),
                ),
                Positioned(
                  right: 10.w,
                  bottom: 10.h,
                  child: Material(
                    color: Fw69Colors.neutralSurface,
                    borderRadius: BorderRadius.circular(8.r),
                    child: InkWell(
                      onTap: onOpenNavigation,
                      borderRadius: BorderRadius.circular(8.r),
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.open_in_full, size: 14.sp),
                            SizedBox(width: 4.w),
                            Text('Open navigation', style: TextStyle(fontSize: 11.sp, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          IntrinsicHeight(
            child: Row(
              children: [
                _StatCell(icon: Icons.apartment_outlined, label: '${incident.structures}', sub: 'Structures'),
                VerticalDivider(width: 1.w, color: Fw69Colors.neutralDivider),
                _StatCell(icon: Icons.home_outlined, label: '${incident.families}', sub: 'Families'),
                VerticalDivider(width: 1.w, color: Fw69Colors.neutralDivider),
                _StatCell(icon: Icons.warning_amber_outlined, label: incident.alarm.replaceAll(' alarm', ''), sub: 'Alarm'),
                VerticalDivider(width: 1.w, color: Fw69Colors.neutralDivider),
                _StatCell(icon: Icons.navigation_outlined, label: '${incident.etaMin}m', sub: 'ETA'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCell extends StatelessWidget {
  const _StatCell({required this.icon, required this.label, required this.sub});

  final IconData icon;
  final String label;
  final String sub;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 12.h, horizontal: 4.w),
        child: Column(
          children: [
            Icon(icon, size: 18.sp, color: Fw69Colors.neutralTextMuted),
            SizedBox(height: 4.h),
            Text(label, style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.sp)),
            Text(sub, style: TextStyle(fontSize: 10.sp, color: Fw69Colors.neutralTextMuted)),
          ],
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.incident});

  final AssignedIncident incident;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: EdgeInsets.all(14.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(incident.summary, style: TextStyle(fontSize: 14.sp, height: 1.4)),
            if (incident.hazards.isNotEmpty) ...[
              SizedBox(height: 12.h),
              ...incident.hazards.map(
                (h) => Padding(
                  padding: EdgeInsets.only(bottom: 6.h),
                  child: Container(
                    width: double.infinity,
                    padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
                    decoration: BoxDecoration(
                      color: Fw69Colors.alertMediumBg,
                      borderRadius: BorderRadius.circular(8.r),
                      border: Border.all(color: Fw69Colors.alertMediumBorder),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.warning_amber_rounded, size: 16.sp, color: Fw69Colors.alertMediumText),
                        SizedBox(width: 8.w),
                        Expanded(
                          child: Text(
                            h,
                            style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w600, color: Fw69Colors.alertMediumText),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            SizedBox(height: 12.h),
            Text(
              '${incident.landmark} · Barangay 69, Tondo, Manila · Team ${incident.teamName}',
              style: TextStyle(fontSize: 11.sp, color: Fw69Colors.neutralTextMuted, height: 1.35),
            ),
          ],
        ),
      ),
    );
  }
}

class _LiveMediaCard extends StatelessWidget {
  const _LiveMediaCard({required this.incident});

  final AssignedIncident incident;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: EdgeInsets.all(12.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10.r),
              child: Stack(
                children: [
                  AspectRatio(
                    aspectRatio: 16 / 9,
                    child: ColoredBox(
                      color: Fw69Colors.neutralText,
                      child: Center(
                        child: Icon(Icons.videocam, size: 48.sp, color: Colors.white24),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 10.h,
                    left: 10.w,
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                      decoration: BoxDecoration(color: Fw69Colors.primary, borderRadius: BorderRadius.circular(6.r)),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.circle, size: 8.sp, color: Colors.white),
                          SizedBox(width: 4.w),
                          Text('LIVE', style: TextStyle(color: Colors.white, fontSize: 10.sp, fontWeight: FontWeight.w800)),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    top: 10.h,
                    right: 10.w,
                    child: Text('28:00', style: TextStyle(color: Colors.white, fontSize: 12.sp, fontWeight: FontWeight.w600)),
                  ),
                  Positioned(
                    right: 10.w,
                    bottom: 10.h,
                    child: Row(
                      children: [
                        _MediaOverlayButton(icon: Icons.volume_off_outlined),
                        SizedBox(width: 8.w),
                        _MediaOverlayButton(icon: Icons.open_in_full),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: 10.h),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Barangay CCTV · Cam 04 Herbosa',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.sp),
                  ),
                ),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: Fw69Colors.teamAvailableBg,
                    borderRadius: BorderRadius.circular(6.r),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.verified_user_outlined, size: 14.sp, color: Fw69Colors.teamAvailableText),
                      SizedBox(width: 4.w),
                      Text('Verified', style: TextStyle(fontSize: 11.sp, fontWeight: FontWeight.w600, color: Fw69Colors.teamAvailableText)),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: 4.h),
            Text(
              'Herbosa St, facing north · Since 14:10 · Brgy. 69 CCTV',
              style: TextStyle(fontSize: 11.sp, color: Fw69Colors.neutralTextMuted),
            ),
            SizedBox(height: 10.h),
            Row(
              children: [
                _MediaThumb(label: 'LIVE', active: true),
                SizedBox(width: 8.w),
                _MediaThumb(label: 'VIDEO'),
                SizedBox(width: 8.w),
                _MediaThumb(label: 'PHOTO'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MediaOverlayButton extends StatelessWidget {
  const _MediaOverlayButton({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black45,
      borderRadius: BorderRadius.circular(8.r),
      child: Padding(
        padding: EdgeInsets.all(6.w),
        child: Icon(icon, color: Colors.white, size: 18.sp),
      ),
    );
  }
}

class _UpdatesSection extends StatelessWidget {
  const _UpdatesSection({required this.updates});

  final List<IncidentUpdate> updates;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: updates.isEmpty
          ? Padding(
              padding: EdgeInsets.all(16.w),
              child: Text('No updates yet.', style: TextStyle(color: Fw69Colors.neutralTextMuted, fontSize: 13.sp)),
            )
          : Column(
              children: [
                for (var i = 0; i < updates.length; i++) ...[
                  Padding(
                    padding: EdgeInsets.fromLTRB(14.w, 14.h, 14.w, 14.h),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(updates[i].text, style: TextStyle(fontSize: 14.sp, height: 1.35)),
                        SizedBox(height: 8.h),
                        Text(
                          '${updates[i].author} · ${updates[i].timeLabel}',
                          style: TextStyle(fontSize: 11.sp, color: Fw69Colors.neutralTextMuted),
                        ),
                      ],
                    ),
                  ),
                  if (i < updates.length - 1) const Divider(height: 1, color: Fw69Colors.neutralDivider),
                ],
              ],
            ),
    );
  }
}

class _MediaThumb extends StatelessWidget {
  const _MediaThumb({required this.label, this.active = false});

  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: AspectRatio(
        aspectRatio: 16 / 10,
        child: Container(
          decoration: BoxDecoration(
            color: Fw69Colors.neutralBg,
            borderRadius: BorderRadius.circular(8.r),
            border: Border.all(color: active ? Fw69Colors.primary : Fw69Colors.neutralBorder, width: active ? 2.w : 1),
          ),
          alignment: Alignment.bottomLeft,
          child: Padding(
            padding: EdgeInsets.all(6.w),
            child: Text(
              label,
              style: TextStyle(fontSize: 9.sp, fontWeight: FontWeight.w800, color: Fw69Colors.neutralTextMuted),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReinforcementCard extends StatelessWidget {
  const _ReinforcementCard({required this.reinforcement, this.onRequest});

  final Reinforcement? reinforcement;
  final VoidCallback? onRequest;

  @override
  Widget build(BuildContext context) {
    if (reinforcement != null) {
      return ReinforcementPeachCard(reinforcement: reinforcement!);
    }
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: EdgeInsets.all(14.w),
        child: Row(
          children: [
            Container(
              width: 44.w,
              height: 44.h,
              decoration: BoxDecoration(
                color: Fw69Colors.neutralBg,
                shape: BoxShape.circle,
                border: Border.all(color: Fw69Colors.neutralBorder),
              ),
              child: Icon(Icons.groups_outlined, color: Fw69Colors.neutralTextMuted, size: 22.sp),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'No reinforcement requested',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.sp),
                  ),
                  Text(
                    'Request extra personnel, teams or equipment',
                    style: TextStyle(fontSize: 12.sp, color: Fw69Colors.neutralTextMuted),
                  ),
                ],
              ),
            ),
            if (onRequest != null)
              OutlinedButton(
                onPressed: onRequest,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Fw69Colors.neutralText,
                  side: const BorderSide(color: Fw69Colors.neutralBorder),
                ),
                child: Text('Request', style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w600)),
              ),
          ],
        ),
      ),
    );
  }
}

class _TimelineCard extends StatelessWidget {
  const _TimelineCard({required this.incident});

  final AssignedIncident incident;

  @override
  Widget build(BuildContext context) {
    final events = [...incident.timeline];
    final pending = _pendingSteps(incident);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: EdgeInsets.fromLTRB(14.w, 14.h, 14.w, 8.h),
        child: Column(
          children: [
            for (var i = 0; i < events.length; i++) _TimelineRow(event: events[i], isLast: false, pending: false, active: i == events.length - 1),
            for (var j = 0; j < pending.length; j++)
              _TimelineRow(
                event: TimelineEvent(label: pending[j], timeLabel: 'pending'),
                isLast: j == pending.length - 1,
                pending: true,
                active: false,
              ),
          ],
        ),
      ),
    );
  }

  List<String> _pendingSteps(AssignedIncident inc) {
    final labels = inc.timeline.map((e) => e.label.toLowerCase()).toList();
    final out = <String>[];
    if (!labels.any((l) => l.contains('navigation'))) out.add('Team started navigation');
    if (!labels.any((l) => l.contains('arrived') || l.contains('on scene'))) out.add('Team arrived');
    if (!inc.status.isComplete && !labels.any((l) => l.contains('contained'))) out.add('Fire contained');
    if (inc.status == IncidentStatus.responding) {
      return out;
    }
    if (inc.status.isOnSceneBucket) {
      return out.where((s) => s != 'Team started navigation').toList();
    }
    return out;
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.event,
    required this.isLast,
    required this.pending,
    required this.active,
  });

  final TimelineEvent event;
  final bool isLast;
  final bool pending;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final dotColor = pending ? Fw69Colors.neutralBorder : (active ? Fw69Colors.neutralText : Fw69Colors.neutralSurface);
    final border = pending ? Fw69Colors.neutralBorder : (active ? Fw69Colors.neutralText : Fw69Colors.neutralBorder);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 28.w,
            child: Column(
              children: [
                Container(
                  width: 24.w,
                  height: 24.h,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: border, width: pending ? 1.5 : 2),
                  ),
                  child: pending
                      ? null
                      : Icon(
                          active ? Icons.thumb_up_alt_outlined : Icons.check,
                          size: 12.sp,
                          color: active ? Colors.white : Fw69Colors.neutralTextMuted,
                        ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(width: 2.w, color: pending ? Fw69Colors.neutralDivider : Fw69Colors.neutralBorder),
                  ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 14.h, left: 4.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    event.label,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.sp,
                      color: pending ? Fw69Colors.neutralTextMuted : Fw69Colors.neutralText,
                    ),
                  ),
                  if (!pending && event.detail != null && event.detail!.isNotEmpty)
                    Text(event.detail!, style: TextStyle(fontSize: 12.sp, color: Fw69Colors.neutralTextMuted)),
                  Text(
                    pending ? 'pending' : event.timeLabel,
                    style: TextStyle(fontSize: 11.sp, color: Fw69Colors.neutralTextMuted),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailActionBar extends StatelessWidget {
  const _DetailActionBar({
    required this.incident,
    required this.onNavigate,
    required this.onMarkOnScene,
    required this.onReinforce,
    required this.onMarkContained,
    required this.onMarkResolved,
  });

  final AssignedIncident incident;
  final VoidCallback onNavigate;
  final VoidCallback onMarkOnScene;
  final VoidCallback onReinforce;
  final VoidCallback onMarkContained;
  final VoidCallback onMarkResolved;

  @override
  Widget build(BuildContext context) {
    final status = incident.status;
    final navTrio = status == IncidentStatus.dispatched || status == IncidentStatus.responding;
    final onScene = status == IncidentStatus.onScene;
    final contained = status == IncidentStatus.contained;
    final complete = status.isComplete;

    if (complete) {
      return Material(
        color: Fw69Colors.neutralSurface,
        elevation: 8,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 14.h),
            child: Text(
              'Incident ${status.label.toLowerCase()} · actions closed',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13.sp, color: Fw69Colors.neutralTextMuted, fontWeight: FontWeight.w600),
            ),
          ),
        ),
      );
    }

    String primaryLabel;
    VoidCallback? primaryAction;
    IconData primaryIcon;
    if (navTrio) {
      primaryLabel = status == IncidentStatus.responding
          ? 'Resume Navigation · ${incident.etaMin} min'
          : 'Start Navigation · ${incident.etaMin} min';
      primaryAction = onNavigate;
      primaryIcon = Icons.navigation;
    } else if (onScene) {
      primaryLabel = 'Mark Fire Contained';
      primaryAction = onMarkContained;
      primaryIcon = Icons.shield_outlined;
    } else if (contained) {
      primaryLabel = 'Mark Resolved';
      primaryAction = onMarkResolved;
      primaryIcon = Icons.check_circle_outline;
    } else {
      primaryLabel = 'Start Navigation · ${incident.etaMin} min';
      primaryAction = onNavigate;
      primaryIcon = Icons.navigation;
    }

    final showMarkOnScene = navTrio;
    final showReinforce = !complete;

    return Material(
      color: Fw69Colors.neutralSurface,
      elevation: 8,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 10.h),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: double.infinity,
                height: 48.h,
                child: FilledButton.icon(
                  onPressed: primaryAction,
                  style: FilledButton.styleFrom(
                    backgroundColor: Fw69Colors.primary,
                    disabledBackgroundColor: Fw69Colors.neutralBorder,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                  ),
                  icon: Icon(primaryIcon, size: 18.sp, color: Colors.white),
                  label: Text(
                    primaryLabel,
                    style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w600, color: Colors.white),
                  ),
                ),
              ),
              if (showMarkOnScene || showReinforce) ...[
                SizedBox(height: 8.h),
                Row(
                  children: [
                    if (showMarkOnScene)
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: onMarkOnScene,
                          style: OutlinedButton.styleFrom(
                            padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 12.h),
                            minimumSize: Size(0, 44.h),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                            side: const BorderSide(color: Fw69Colors.neutralBorder),
                          ),
                          icon: Icon(Icons.location_on_outlined, size: 16.sp),
                          label: Text(
                            'Mark On Scene',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    if (showMarkOnScene && showReinforce) SizedBox(width: 8.w),
                    if (showReinforce)
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: onReinforce,
                          style: OutlinedButton.styleFrom(
                            padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 12.h),
                            minimumSize: Size(0, 44.h),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                            side: const BorderSide(color: Fw69Colors.neutralBorder),
                          ),
                          icon: Icon(Icons.group_add_outlined, size: 16.sp),
                          label: Text(
                            'Reinforce',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
