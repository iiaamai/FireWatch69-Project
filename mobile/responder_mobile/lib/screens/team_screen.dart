import 'package:flutter/material.dart';

import '../fw_screen.dart';


import '../app.dart';
import '../constants.dart';
import '../data/seed_data.dart' show responderTeamAvgResponse, responderTeamShift;
import '../models/models.dart';
import '../widgets/fw_widgets.dart';
import '../widgets/member_sheet.dart';

class TeamScreen extends StatelessWidget {
  const TeamScreen({super.key});

  static const _statuses = MemberStatus.values;

  @override
  Widget build(BuildContext context) {
    final state = ResponderScope.of(context);
    final members = state.teamMembers;
    if (members.isEmpty) {
      return Scaffold(
        backgroundColor: Fw69Colors.neutralBg,
        appBar: AppBar(title: const Text('Team')),
        body: const Center(child: Text('No team roster available.')),
      );
    }
    final teamLeader = members.any((m) => m.isLeader)
        ? members.firstWhere((m) => m.isLeader)
        : members.first;
    final roster = members.where((m) => m.id != teamLeader.id).toList();
    final profile = state.profile;

    return Scaffold(
      backgroundColor: Fw69Colors.neutralBg,
      appBar: AppBar(
        toolbarHeight: fw69AppBarHeight,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              profile.station,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    letterSpacing: 0.6,
                    fontWeight: FontWeight.w600,
                    color: Fw69Colors.neutralTextMuted,
                  ),
            ),
            SizedBox(height: 2.h),
            Text(
              'Team',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: Fw69Colors.neutralText,
                    height: 1.1,
                  ),
            ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: Fw69Colors.neutralBorder),
        ),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, fw69NavClearance),
        children: [
          _HeroCard(leader: teamLeader, profile: profile, memberCount: members.length),
          SizedBox(height: 20.h),
          Text(
            'TEAM STATUS',
            style: TextStyle(
              fontSize: 11.sp,
              letterSpacing: 0.6,
              fontWeight: FontWeight.w600,
              color: Fw69Colors.neutralTextMuted,
            ),
          ),
          SizedBox(height: 8.h),
          Row(
            children: _statuses.map((s) {
              final count = members.where((m) => m.status == s).length;
              return Expanded(child: _StatusTile(status: s, count: count));
            }).toList(),
          ),
          SizedBox(height: 20.h),
          Row(
            children: [
              Icon(Icons.workspace_premium_outlined, size: 14, color: Fw69Colors.neutralTextMuted),
              SizedBox(width: 6.w),
              Text(
                'TEAM LEADER',
                style: TextStyle(
                  fontSize: 11.sp,
                  letterSpacing: 0.6,
                  fontWeight: FontWeight.w600,
                  color: Fw69Colors.neutralTextMuted,
                ),
              ),
            ],
          ),
          SizedBox(height: 8.h),
          Card(
            margin: EdgeInsets.zero,
            child: _MemberRow(member: teamLeader, showCall: false, profile: profile),
          ),
          SizedBox(height: 20.h),
          Row(
            children: [
              Expanded(
                child: Text(
                  'TEAM MEMBERS',
                  style: TextStyle(
                    fontSize: 11.sp,
                    letterSpacing: 0.6,
                    fontWeight: FontWeight.w600,
                    color: Fw69Colors.neutralTextMuted,
                  ),
                ),
              ),
              Text(
                '${roster.length} / ${members.length}',
                style: TextStyle(fontSize: 11.sp, fontWeight: FontWeight.w600, color: Fw69Colors.neutralTextMuted),
              ),
            ],
          ),
          SizedBox(height: 8.h),
          Card(
            margin: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < roster.length; i++) ...[
                  _MemberRow(member: roster[i], showCall: true),
                  if (i < roster.length - 1)
                    Divider(height: 1.h, indent: 72, color: Fw69Colors.neutralDivider),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.leader, required this.profile, required this.memberCount});

  final TeamMember leader;
  final ResponderProfile profile;
  final int memberCount;

  @override
  Widget build(BuildContext context) {
    final leaderShort = _heroLeaderLabel(profile);
    return Card(
      margin: EdgeInsets.zero,
      color: Fw69Colors.neutralText,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
      child: Padding(
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.apartment_outlined, size: 14, color: Colors.white.withValues(alpha: 0.55)),
                SizedBox(width: 6.w),
                Text(
                  profile.department.toUpperCase(),
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.55), fontSize: 10.sp, letterSpacing: 0.5),
                ),
              ],
            ),
            SizedBox(height: 8.h),
            Text(profile.team, style: TextStyle(color: Colors.white, fontSize: 20.sp, fontWeight: FontWeight.w800)),
            SizedBox(height: 4.h),
            Text(responderTeamShift, style: TextStyle(color: Colors.white.withValues(alpha: 0.55), fontSize: 12.sp)),
            SizedBox(height: 16.h),
            Row(
              children: [
                Expanded(child: _heroStat('LEADER', leaderShort)),
                SizedBox(width: 8.w),
                Expanded(child: _heroStat('MEMBERS', '$memberCount', icon: Icons.groups_outlined)),
                SizedBox(width: 8.w),
                Expanded(child: _heroStat('AVG RESP.', responderTeamAvgResponse, icon: Icons.timer_outlined)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String _heroLeaderLabel(ResponderProfile profile) {
    final parts = profile.fullName.split(' ').where((p) => p.isNotEmpty).toList();
    if (parts.length >= 2) return '${parts[0]} ${parts[1]}';
    return parts.isEmpty ? profile.fullName : parts.first;
  }

  static Widget _heroStat(String label, String value, {IconData? icon}) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 11.h),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 12, color: Colors.white.withValues(alpha: 0.5)),
                SizedBox(width: 4.w),
              ],
              Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.5), fontSize: 9.sp, letterSpacing: 0.4)),
            ],
          ),
          SizedBox(height: 4.h),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13.sp),
          ),
        ],
      ),
    );
  }
}

class _StatusTile extends StatelessWidget {
  const _StatusTile({required this.status, required this.count});

  final MemberStatus status;
  final int count;

  @override
  Widget build(BuildContext context) {
    final active = count > 0;
    final (bg, border, fg) = switch (status) {
      MemberStatus.available => (
          Fw69Colors.teamAvailableBg,
          Fw69Colors.teamAvailableBorder,
          Fw69Colors.teamAvailableText,
        ),
      MemberStatus.dispatched => (
          active ? Fw69Colors.teamDispatchedBg : Fw69Colors.neutralSurface,
          active ? Fw69Colors.teamDispatchedBorder : Fw69Colors.neutralBorder,
          active ? Fw69Colors.teamDispatchedText : Fw69Colors.neutralTextMuted,
        ),
      MemberStatus.responding => (
          active ? Fw69Colors.teamEnRouteBg : Fw69Colors.neutralSurface,
          active ? Fw69Colors.teamEnRouteBorder : Fw69Colors.neutralBorder,
          active ? Fw69Colors.teamEnRouteText : Fw69Colors.neutralTextMuted,
        ),
      MemberStatus.onScene => (
          active ? Fw69Colors.teamOnSceneBg : Fw69Colors.neutralSurface,
          active ? Fw69Colors.teamOnSceneBorder : Fw69Colors.neutralBorder,
          active ? Fw69Colors.teamOnSceneText : Fw69Colors.neutralTextMuted,
        ),
      MemberStatus.unavailable => (
          active ? Fw69Colors.teamUnavailableBg : Fw69Colors.neutralSurface,
          active ? Fw69Colors.teamUnavailableBorder : Fw69Colors.neutralBorder,
          active ? Fw69Colors.teamUnavailableText : Fw69Colors.neutralTextMuted,
        ),
    };
    final icon = switch (status) {
      MemberStatus.available => Icons.check_circle_outline,
      MemberStatus.dispatched => Icons.cell_tower_outlined,
      MemberStatus.responding => Icons.local_shipping_outlined,
      MemberStatus.onScene => Icons.location_on_outlined,
      MemberStatus.unavailable => Icons.block,
    };

    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 2.w),
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 9.h, horizontal: 4.w),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(10.r),
          border: Border.all(color: border, width: active ? 1.5 : 1),
        ),
        child: Column(
          children: [
            Icon(icon, size: 16, color: fg),
            SizedBox(height: 4.h),
            Text('$count', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16.sp, color: fg)),
            Text(
              status.label,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: TextStyle(fontSize: 8.sp, fontWeight: FontWeight.w600, height: 1.1, color: fg),
            ),
          ],
        ),
      ),
    );
  }
}

class _MemberRow extends StatelessWidget {
  const _MemberRow({required this.member, required this.showCall, this.profile});

  final TeamMember member;
  final bool showCall;
  final ResponderProfile? profile;

  void _openSheet(BuildContext context) {
    final state = ResponderScope.of(context);
    VoidCallback? onAssignment;
    if (member.assignmentCode.startsWith('FW69')) {
      onAssignment = () {
        Navigator.of(context).pop();
        for (final i in state.incidents) {
          if (i.incidentCode == member.assignmentCode) {
            state.openIncident(i.id);
            break;
          }
        }
      };
    }
    showMemberSheet(context, member, onOpenAssignment: onAssignment);
  }

  String _displayName() {
    if (member.isLeader && member.isYou && profile != null) {
      return '${profile!.rank} ${profile!.fullName} (You)';
    }
    return '${member.rank} ${member.name}${member.isYou ? ' (You)' : ''}';
  }

  String _subtitle() {
    if (member.isLeader && profile != null) {
      return '${member.role} · ${profile!.station}';
    }
    return '${member.role} · ${member.location}';
  }

  @override
  Widget build(BuildContext context) {
    final initials = member.name.split(' ').map((p) => p.isNotEmpty ? p[0] : '').take(2).join();
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: Fw69Colors.neutralBg,
            child: Text(
              initials,
              style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w600, color: Fw69Colors.neutralText),
            ),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: InkWell(
              onTap: () => _openSheet(context),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _displayName(),
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.sp),
                  ),
                  SizedBox(height: 3.h),
                  Text(
                    _subtitle(),
                    style: TextStyle(fontSize: 12.sp, color: Fw69Colors.neutralTextMuted, height: 1.25),
                  ),
                  SizedBox(height: 8.h),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      MemberStatusChip(status: member.status),
                      if (member.assignmentCode.startsWith('FW69'))
                        Text(
                          member.assignmentCode,
                          style: TextStyle(fontSize: 11.sp, color: Fw69Colors.neutralTextMuted),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            icon: Icon(Icons.chevron_right, color: Fw69Colors.neutralTextMuted, size: 22.sp),
            onPressed: () => _openSheet(context),
          ),
          if (showCall) ...[
            SizedBox(width: 4.w),
            Material(
              color: Fw69Colors.actionPhone,
              borderRadius: BorderRadius.circular(12.r),
              child: InkWell(
                onTap: () => mockTelCall(context, member.phone),
                borderRadius: BorderRadius.circular(12.r),
                child: SizedBox(
                  width: 48,
                  height: 48,
                  child: Icon(Icons.phone, color: Colors.white, size: 22.sp),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
