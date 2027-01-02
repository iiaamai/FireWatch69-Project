import 'package:flutter/material.dart';
import 'package:firewatch_ui/firewatch_selection_field.dart';

import '../fw_screen.dart';


import '../app.dart';
import '../constants.dart';
import '../models/models.dart';
import '../widgets/fw_widgets.dart';
import '../widgets/manila_map.dart';

class IncidentsScreen extends StatefulWidget {
  const IncidentsScreen({super.key});

  @override
  State<IncidentsScreen> createState() => _IncidentsScreenState();
}

class _IncidentsScreenState extends State<IncidentsScreen> {
  String _bucket = 'enroute';
  bool _mapView = false;
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _setBucket(String bucket) {
    setState(() { _bucket = bucket; _query = ''; _search.clear(); });
  }

  @override
  Widget build(BuildContext context) {
    final state = ResponderScope.of(context);
    final active = state.activeAssignment;
    final matches = state.bucket(_bucket).where((incident) {
      final query = _query.trim().toLowerCase();
      return query.isEmpty ||
          '${incident.incidentCode} · ${incident.addressText}'.toLowerCase().contains(query);
    }).toList();
    final list = matches;

    return Scaffold(
      backgroundColor: Fw69Colors.neutralBg,
      body: RefreshIndicator(
        onRefresh: () => ResponderScope.of(context).refreshLiveData(),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Header(active: active),
                const Divider(height: 1, thickness: 1, color: Fw69Colors.neutralBorder),
              ],
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 24.h),
            sliver: SliverList.list(
              children: [
                if (state.liveLoading)
                  Padding(
                    padding: EdgeInsets.only(bottom: 12.h),
                    child: LinearProgressIndicator(minHeight: 3.h),
                  ),
                if (state.liveError != null && !state.useMock)
                  Padding(
                    padding: EdgeInsets.only(bottom: 12.h),
                    child: Material(
                      color: Fw69Colors.alertCriticalBg,
                      borderRadius: BorderRadius.circular(8.r),
                      child: Padding(
                        padding: EdgeInsets.all(12.w),
                        child: Text(
                          state.liveError!,
                          style: TextStyle(color: Fw69Colors.alertCriticalText, fontSize: 13.sp),
                        ),
                      ),
                    ),
                  ),
                FireWatchSelectionField<AssignedIncident>(
                  label: 'Search incidents in this tab',
                  controller: _search,
                  minQueryLength: 1,
                  options: matches,
                  labelFor: (i) => '${i.incidentCode} · ${i.addressText}',
                  onQueryChanged: (query) => setState(() => _query = query),
                  onSelected: (i) => setState(() {
                    _query = '${i.incidentCode} · ${i.addressText}';
                    _search.text = _query;
                  }),
                ),
                SizedBox(height: 12.h),
                Row(
                  children: [
                    Expanded(
                      child: Fw69SegmentedTrack(
                        children: [
                          Fw69SegmentedTab(
                            label: 'En Route',
                            count: state.bucket('enroute').length,
                            selected: _bucket == 'enroute',
                            onTap: () => _setBucket('enroute'),
                          ),
                          Fw69SegmentedTab(
                            label: 'On Scene',
                            count: state.bucket('onscene').length,
                            selected: _bucket == 'onscene',
                            onTap: () => _setBucket('onscene'),
                          ),
                          Fw69SegmentedTab(
                            label: 'Completed',
                            count: state.bucket('completed').length,
                            selected: _bucket == 'completed',
                            onTap: () => _setBucket('completed'),
                          ),
                        ],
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
                  Container(
                    decoration: BoxDecoration(
                      color: Fw69Colors.neutralSurface,
                      borderRadius: BorderRadius.circular(16.r),
                      border: Border.all(color: Fw69Colors.neutralBorder),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(12.w, 12.h, 12.w, 12.h),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ManilaMap(
                            height: 220,
                            incidentMarkers: state.signedIn
                                ? [for (final incident in list) if (incident.currentMapPoint case final point?) (point: point, severity: incident.severity.name, active: true, responder: false)]
                                : const [],
                          ),
                          SizedBox(height: 10.h),
                          Text(
                            list.isEmpty ? 'No incidents in this tab' : 'Tap a card below · ${list.length} shown',
                            style: TextStyle(fontSize: 12.sp, color: Fw69Colors.neutralTextMuted),
                          ),
                        ],
                      ),
                    ),
                  )
                else if (list.isEmpty && _query.trim().isNotEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: Text('No incidents match this search.')),
                  )
                else if (list.isEmpty)
                  _BucketEmptyState(bucket: _bucket)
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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'FireWatch 69',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16.sp),
                        ),
                        Text(
                          state.profile.team.replaceAll(' Team', '').toUpperCase(),
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.55),
                            fontSize: 11.sp,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ],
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
                    color: Fw69Colors.neutralSurfaceDark,
                    borderRadius: BorderRadius.circular(16.r),
                    border: Border.all(color: Fw69Colors.primary, width: 1.5),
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
                              onPressed: () {
                                final id = active!.id;
                                if (state.hasDeparted(id)) {
                                  state.resumeNavigation(id);
                                } else {
                                  state.startNavigation(id);
                                }
                              },
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.navigation, size: 16.sp),
                                  SizedBox(width: 4.w),
                                  Flexible(
                                    child: Text(
                                      state.hasDeparted(active!.id) ? 'Resume' : 'Start Navigation',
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

class _BucketEmptyState extends StatelessWidget {
  const _BucketEmptyState({required this.bucket});

  final String bucket;

  @override
  Widget build(BuildContext context) {
    final (icon, title, message) = switch (bucket) {
      'onscene' => (
          Icons.location_on_outlined,
          'No on-scene incidents',
          'Assignments move here after you mark on scene or contain a fire.',
        ),
      'completed' => (
          Icons.check_circle_outline,
          'No completed incidents',
          'Resolved and closed incidents appear in this tab for reference.',
        ),
      _ => (
          Icons.local_shipping_outlined,
          'No en route assignments',
          'Dispatched and responding incidents show here until you arrive on scene.',
        ),
    };

    return Container(
      padding: EdgeInsets.all(24.w),
      decoration: BoxDecoration(
        color: Fw69Colors.neutralSurface,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: Fw69Colors.neutralBorder),
      ),
      child: Column(
        children: [
          Icon(icon, size: 32.sp, color: Fw69Colors.neutralTextMuted),
          SizedBox(height: 12.h),
          Text(title, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15.sp, color: Fw69Colors.neutralText)),
          SizedBox(height: 6.h),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13.sp, height: 1.35, color: Fw69Colors.neutralTextMuted),
          ),
        ],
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
                Icon(Icons.monitor_heart_outlined, size: 18.sp, color: Fw69Colors.primary),
                SizedBox(width: 8.w),
                Expanded(
                  child: Text(
                    'Realtime assignment feed',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.sp, color: Fw69Colors.neutralText),
                  ),
                ),
                const LiveChip(),
              ],
            ),
          ),
          const Divider(height: 1, thickness: 1, color: Fw69Colors.neutralDivider),
          if (items.isEmpty)
            Padding(
              padding: EdgeInsets.all(16.w),
              child: Text(
                'No assignment updates yet.',
                style: TextStyle(fontSize: 13.sp, color: Fw69Colors.neutralTextMuted),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              itemCount: items.length,
              separatorBuilder: (context, index) => const Divider(height: 1, thickness: 1, color: Fw69Colors.neutralDivider),
              itemBuilder: (context, index) {
                final e = items[index];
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
                            color: severity ? Fw69Colors.alertHighBg : Fw69Colors.neutralBg,
                            borderRadius: BorderRadius.circular(8.r),
                            border: severity ? Border.all(color: Fw69Colors.alertHighBorder) : null,
                          ),
                          child: Icon(
                            _icon(e.kind),
                            size: 18,
                            color: severity ? Fw69Colors.alertHighText : Fw69Colors.neutralTextMuted,
                          ),
                        ),
                        SizedBox(width: 10.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                e.text,
                                style: TextStyle(
                                  fontWeight: severity ? FontWeight.w700 : FontWeight.w500,
                                  fontSize: 14.sp,
                                  color: severity ? Fw69Colors.alertHighText : Fw69Colors.neutralText,
                                ),
                              ),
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
              },
            ),
        ],
      ),
    );
  }
}
