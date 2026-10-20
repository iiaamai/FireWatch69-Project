import 'package:flutter/material.dart';

import '../fw_screen.dart';


import '../app.dart';
import '../constants.dart';
import '../models/models.dart';
import '../state/responder_app_state.dart';
import '../widgets/fw_widgets.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  String _filter = 'all';

  List<AppNotification> _filtered(ResponderAppState state) {
    return state.notifications.where((n) {
      if (_filter == 'unread') return !n.read;
      if (_filter == 'urgent') return n.urgent;
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final state = ResponderScope.of(context);
    final filtered = _filtered(state);
    const groups = ['Today', 'Earlier'];

    return Scaffold(
      backgroundColor: Fw69Colors.neutralBg,
      appBar: AppBar(
        toolbarHeight: fw69AppBarHeight,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '${state.unreadCount} unread',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    letterSpacing: 0.6,
                    fontWeight: FontWeight.w600,
                    color: Fw69Colors.neutralTextMuted,
                  ),
            ),
            SizedBox(height: 2.h),
            Text(
              'Notifications',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: Fw69Colors.neutralText,
                    height: 1.1,
                  ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: EdgeInsets.only(right: 12.w),
            child: Center(
              child: OutlinedButton(
                onPressed: state.unreadCount == 0 ? null : state.markAllRead,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Fw69Colors.neutralText,
                  side: const BorderSide(color: Fw69Colors.neutralBorder),
                  padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                  textStyle: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w600),
                  visualDensity: VisualDensity.compact,
                ),
                child: Text('Mark all read'),
              ),
            ),
          ),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 8.h),
              child: Row(
                children: [
                  _FilterPill(
                    label: 'All',
                    selected: _filter == 'all',
                    onTap: () => setState(() => _filter = 'all'),
                  ),
                  SizedBox(width: 8.w),
                  _FilterPill(
                    label: 'Unread',
                    selected: _filter == 'unread',
                    onTap: () => setState(() => _filter = 'unread'),
                  ),
                  SizedBox(width: 8.w),
                  _FilterPill(
                    label: 'Urgent',
                    selected: _filter == 'urgent',
                    onTap: () => setState(() => _filter = 'urgent'),
                  ),
                ],
              ),
            ),
          ),
          if (filtered.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, fw69NavClearance),
                child: Card(
                  child: Padding(
                    padding: EdgeInsets.all(24.w),
                    child: Text("You're all caught up. New fire alerts will appear here."),
                  ),
                ),
              ),
            )
          else
            ...groups.expand((g) {
              final items = filtered.where((n) => n.group == g).toList();
              if (items.isEmpty) return <Widget>[];
              return [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 8.h),
                    child: Text(
                      g.toUpperCase(),
                      style: TextStyle(
                        fontSize: 11.sp,
                        letterSpacing: 0.6,
                        fontWeight: FontWeight.w600,
                        color: Fw69Colors.neutralTextMuted,
                      ),
                    ),
                  ),
                ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(16.w, 0.h, 16.w, 0.h),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, i) => Padding(
                        padding: EdgeInsets.only(bottom: 10.h.h),
                        child: _NotificationCard(n: items[i]),
                      ),
                      childCount: items.length,
                    ),
                  ),
                ),
              ];
            }),
          SliverToBoxAdapter(child: SizedBox(height: fw69NavClearance)),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: selected ? Fw69Colors.neutralText : Fw69Colors.neutralSurface,
        borderRadius: BorderRadius.circular(20.r),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20.r),
          child: Container(
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20.r),
              border: Border.all(color: selected ? Fw69Colors.neutralText : Fw69Colors.neutralBorder),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14.sp,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : Fw69Colors.neutralTextMuted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

IconData _typeIcon(String type) {
  return switch (type) {
    'New assignment' => Icons.local_fire_department_outlined,
    'Severity update' => Icons.campaign_outlined,
    'Location update' => Icons.location_on_outlined,
    'Team member status' => Icons.person_outline,
    'Reinforcement request' || 'Reinforcement dispatched' => Icons.groups_outlined,
    'Responder arrival' => Icons.location_on_outlined,
    'Status update' => Icons.sync,
    'Incident resolved' => Icons.check_circle_outline,
    _ => Icons.notifications_outlined,
  };
}

class _NotificationCard extends StatelessWidget {
  const _NotificationCard({required this.n});

  final AppNotification n;

  @override
  Widget build(BuildContext context) {
    final state = ResponderScope.of(context);
    final urgentUnread = n.urgent && !n.read;
    final iconBg = urgentUnread ? Fw69Colors.primary : Fw69Colors.neutralBg;
    final iconFg = urgentUnread ? Colors.white : Fw69Colors.neutralTextMuted;

    return Material(
      color: urgentUnread ? Fw69Colors.alertCriticalBg : Fw69Colors.neutralSurface,
      borderRadius: BorderRadius.circular(16.r),
      child: InkWell(
        onTap: () {
          state.markRead(n.id);
          state.openIncident(n.incidentId);
        },
        borderRadius: BorderRadius.circular(16.r),
        child: Container(
          padding: EdgeInsets.all(14.w),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(
              color: urgentUnread ? Fw69Colors.alertCriticalBorder : Fw69Colors.neutralBorder,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: Icon(_typeIcon(n.type), color: iconFg, size: 22),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (n.urgent) ...[
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                            decoration: BoxDecoration(
                              color: Fw69Colors.primary,
                              borderRadius: BorderRadius.circular(4.r),
                            ),
                            child: Text(
                              'URGENT',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 9.sp,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                          SizedBox(width: 6.w),
                        ],
                        Expanded(
                          child: Text(
                            n.type,
                            style: TextStyle(fontSize: 11.sp, color: Fw69Colors.neutralTextMuted),
                          ),
                        ),
                        Text(
                          n.timeLabel,
                          style: TextStyle(fontSize: 11.sp, color: Fw69Colors.neutralTextMuted),
                        ),
                        if (!n.read) ...[
                          SizedBox(width: 6.w),
                          Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: Fw69Colors.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ],
                    ),
                    SizedBox(height: 6.h),
                    Text(
                      n.title,
                      style: TextStyle(
                        fontSize: 15.sp,
                        fontWeight: n.read ? FontWeight.w500 : FontWeight.w700,
                        color: Fw69Colors.neutralText,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      n.message,
                      style: TextStyle(fontSize: 13.sp, color: Fw69Colors.neutralTextMuted, height: 1.35),
                    ),
                    SizedBox(height: 10.h),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SeverityChip(severity: n.severity),
                        Text(
                          n.incidentCode,
                          style: TextStyle(fontSize: 11.sp, color: Fw69Colors.neutralTextMuted),
                        ),
                      ],
                    ),
                    SizedBox(height: 6.h),
                    Text(
                      '· ${n.location}',
                      style: TextStyle(fontSize: 11.sp, color: Fw69Colors.neutralTextMuted),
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
