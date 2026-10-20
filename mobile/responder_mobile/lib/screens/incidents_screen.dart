import 'package:flutter/material.dart';

import '../fw_screen.dart';


import '../app.dart';
import '../constants.dart';
import '../models/models.dart';
import '../widgets/fw_widgets.dart';

class IncidentsScreen extends StatefulWidget {
  const IncidentsScreen({super.key});

  @override
  State<IncidentsScreen> createState() => _IncidentsScreenState();
}

class _IncidentsScreenState extends State<IncidentsScreen> {
  String _bucket = 'enroute';
  bool _mapView = false;

  @override
  Widget build(BuildContext context) {
    final state = ResponderScope.of(context);
    final active = state.activeAssignment;
    final list = state.bucket(_bucket);

    return Scaffold(
      backgroundColor: Fw69Colors.neutralBg,
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: _Header(active: active)),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 24.h),
            sliver: SliverList.list(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: EdgeInsets.all(4.w),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE5E7EB),
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        child: Row(
                          children: [
                            _BucketTab(
                              label: 'En Route',
                              count: state.bucket('enroute').length,
                              selected: _bucket == 'enroute',
                              onTap: () => setState(() => _bucket = 'enroute'),
                            ),
                            _BucketTab(
                              label: 'On Scene',
                              count: state.bucket('onscene').length,
                              selected: _bucket == 'onscene',
                              onTap: () => setState(() => _bucket = 'onscene'),
                            ),
                            _BucketTab(
                              label: 'Completed',
                              count: state.bucket('completed').length,
                              selected: _bucket == 'completed',
                              onTap: () => setState(() => _bucket = 'completed'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(width: 8.w),
                    Material(
                      color: Fw69Colors.neutralSurface,
                      borderRadius: BorderRadius.circular(12.r),
                      child: InkWell(
                        onTap: () => setState(() => _mapView = !_mapView),
                        borderRadius: BorderRadius.circular(12.r),
                        child: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12.r),
                            border: Border.all(color: Fw69Colors.neutralBorder),
                          ),
                          child: Icon(
                            _mapView ? Icons.list : Icons.map_outlined,
                            color: Fw69Colors.neutralText,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 12.h),
                if (_mapView)
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        SizedBox(height: 180.h, child: const MapPlaceholder()),
                        Padding(
                          padding: EdgeInsets.all(12.w),
                          child: Text(
                            list.isEmpty ? 'No incidents in this tab' : 'Tap a card below · ${list.length} shown',
                            style: TextStyle(fontSize: 12.sp, color: Fw69Colors.neutralTextMuted),
                          ),
                        ),
                      ],
                    ),
                  )
                else if (list.isEmpty)
                  Container(
                    padding: EdgeInsets.all(24.w),
                    decoration: BoxDecoration(
                      color: Fw69Colors.neutralSurface,
                      borderRadius: BorderRadius.circular(16.r),
                      border: Border.all(color: Fw69Colors.neutralBorder, style: BorderStyle.solid),
                    ),
                    child: Text('No fire incidents here. New assignments appear automatically.'),
                  )
                else
                  ...list.map(
                    (i) => Padding(
                      padding: EdgeInsets.only(bottom: 10.h.h),
                      child: IncidentCard(incident: i, onOpen: () => state.openIncident(i.id)),
                    ),
                  ),
                SizedBox(height: 8.h),
                _FeedCard(feed: state.feed),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.active});

  final AssignedIncident? active;

  @override
  Widget build(BuildContext context) {
    final state = ResponderScope.of(context);
    return ColoredBox(
      color: Fw69Colors.neutralText,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(20.w, 12.h, 20.w, 20.h),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: Fw69Colors.neutralOnDark,
                      borderRadius: BorderRadius.circular(8.r),
                    ),
                    child: const Icon(Icons.local_fire_department, color: Fw69Colors.primary, size: 18),
                  ),
                  SizedBox(width: 10.w),
                  Expanded(
                    child: Text(
                      'FireWatch 69',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16.sp),
                    ),
                  ),
                  const GpsChip(),
                  SizedBox(width: 8.w),
                  const LiveChip(onDark: true),
                ],
              ),
              if (active != null) ...[
                SizedBox(height: 16.h),
                Container(
                  padding: EdgeInsets.all(16.w),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1F2937),
                    borderRadius: BorderRadius.circular(16.r),
                    border: Border.all(color: Fw69Colors.primary.withValues(alpha: 0.4)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'ACTIVE ASSIGNMENT',
                            style: TextStyle(
                              color: Fw69Colors.primary.withValues(alpha: 0.85),
                              fontSize: 11.sp,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.8,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            active!.incidentCode,
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.55), fontSize: 11.sp),
                          ),
                        ],
                      ),
                      SizedBox(height: 8.h),
                      Text(
                        shortAddress(active!.addressText),
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 22.sp, height: 1.15),
                      ),
                      SizedBox(height: 10.h),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          SeverityChip(severity: active!.severity, onDark: true),
                          StatusChip(status: active!.status),
                          Text(
                            active!.alarm,
                            style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 12.sp),
                          ),
                        ],
                      ),
                      SizedBox(height: 14.h),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Icon(Icons.timer_outlined, color: Colors.white54, size: 22),
                          SizedBox(width: 6.w),
                          Text(
                            '${active!.etaMin} min',
                            style: TextStyle(color: Colors.white, fontSize: 28.sp, fontWeight: FontWeight.w800, height: 1),
                          ),
                          SizedBox(width: 8.w),
                          Padding(
                            padding: EdgeInsets.only(bottom: 4.h.h),
                            child: Text(
                              '· ${active!.distanceKm} km',
                              style: TextStyle(color: Colors.white.withValues(alpha: 0.55), fontSize: 16.sp),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 4.h),
                      Text(
                        '${active!.structures} structures · ${active!.families} families affected',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.55), fontSize: 12.sp),
                      ),
                      SizedBox(height: 14.h),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.white,
                                side: BorderSide(color: Colors.white.withValues(alpha: 0.25)),
                                minimumSize: Size(0, 48.h),
                                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 12.h),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                              ),
                              onPressed: () => state.openIncident(active!.id),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Flexible(
                                    child: Text(
                                      'Open incident',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                  Icon(Icons.chevron_right, size: 16.sp, color: Colors.white),
                                ],
                              ),
                            ),
                          ),
                          SizedBox(width: 8.w),
                          Expanded(
                            child: FilledButton(
                              style: FilledButton.styleFrom(
                                minimumSize: Size(0, 48.h),
                                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 12.h),
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                              ),
                              onPressed: () => state.startNavigation(active!.id),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.navigation, size: 16.sp),
                                  SizedBox(width: 4.w),
                                  Flexible(
                                    child: Text(
                                      'Navigate',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _BucketTab extends StatelessWidget {
  const _BucketTab({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: selected ? Fw69Colors.neutralSurface : Colors.transparent,
        borderRadius: BorderRadius.circular(8.r),
        elevation: selected ? 1 : 0,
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
                    style: TextStyle(
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w600,
                      color: selected ? Fw69Colors.neutralText : Fw69Colors.neutralTextMuted,
                    ),
                  ),
                ),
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
            ),
          ),
        ),
      ),
    );
  }
}

class _FeedCard extends StatelessWidget {
  const _FeedCard({required this.feed});

  final List<FeedEvent> feed;

  IconData _icon(FeedKind kind) => switch (kind) {
        FeedKind.assigned => Icons.local_fire_department_outlined,
        FeedKind.updated => Icons.edit_outlined,
        FeedKind.reassigned => Icons.groups_outlined,
        FeedKind.severity => Icons.campaign_outlined,
        FeedKind.reinforcement => Icons.cell_tower_outlined,
        FeedKind.status => Icons.sync,
      };

  @override
  Widget build(BuildContext context) {
    final state = ResponderScope.of(context);
    final items = feed.take(6).toList();
    return Container(
      decoration: BoxDecoration(
        color: Fw69Colors.neutralSurface,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: Fw69Colors.neutralBorder),
      ),
      child: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(16.w, 12.h, 12.w, 12.h),
            child: Row(
              children: [
                const Icon(Icons.ssid_chart, size: 18, color: Fw69Colors.neutralText),
                SizedBox(width: 8.w),
                Expanded(
                  child: Text(
                    'Realtime assignment feed',
                    style: TextStyle(fontWeight: FontWeight.w700, color: Fw69Colors.neutralText),
                  ),
                ),
                const LiveChip(),
              ],
            ),
          ),
          Divider(height: 1.h, color: Fw69Colors.neutralDivider),
          if (items.isEmpty)
            Padding(
              padding: EdgeInsets.all(16.w),
              child: Text('No assignment updates yet.'),
            )
          else
            ...items.map((e) {
              final severity = e.kind == FeedKind.severity;
              return InkWell(
                onTap: () => state.openIncident(e.incidentId),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: severity ? Fw69Colors.alertCriticalBg : Fw69Colors.neutralBg,
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                        child: Icon(
                          _icon(e.kind),
                          size: 18,
                          color: severity ? Fw69Colors.primary : Fw69Colors.neutralTextMuted,
                        ),
                      ),
                      SizedBox(width: 10.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(e.text, style: TextStyle(fontWeight: FontWeight.w500, fontSize: 14.sp)),
                            SizedBox(height: 2.h),
                            Text(
                              '${e.incidentCode} · ${e.timeLabel}',
                              style: TextStyle(fontSize: 12.sp, color: Fw69Colors.neutralTextMuted),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}
