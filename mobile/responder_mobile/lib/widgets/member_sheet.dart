import 'package:flutter/material.dart';

import '../fw_screen.dart';


import '../app.dart';
import '../constants.dart';
import '../models/models.dart';
import 'fw_widgets.dart';

void showMemberSheet(BuildContext context, TeamMember member, {VoidCallback? onOpenAssignment}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _MemberSheet(member: member, onOpenAssignment: onOpenAssignment),
  );
}

class _MemberSheet extends StatelessWidget {
  const _MemberSheet({required this.member, this.onOpenAssignment});

  final TeamMember member;
  final VoidCallback? onOpenAssignment;

  String _displayName(BuildContext context) {
    if (member.isLeader && member.isYou) {
      final p = ResponderScope.of(context).profile;
      return '${p.rank} ${p.fullName}';
    }
    return '${member.rank} ${member.name}';
  }

  @override
  Widget build(BuildContext context) {
    final initials = member.name.split(' ').map((p) => p.isNotEmpty ? p[0] : '').take(2).join();
    return Container(
      margin: EdgeInsets.fromLTRB(12.w, 0.h, 12.w, 12.h),
      padding: EdgeInsets.fromLTRB(20.w, 12.h, 20.w, 24.h),
      decoration: BoxDecoration(
        color: Fw69Colors.neutralSurface,
        borderRadius: BorderRadius.circular(20.r),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(color: Fw69Colors.neutralBorder, borderRadius: BorderRadius.circular(2.r)),
            ),
          ),
          SizedBox(height: 16.h),
          Row(
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: Fw69Colors.neutralBg,
                child: Text(
                  initials,
                  style: TextStyle(fontWeight: FontWeight.w700, color: Fw69Colors.neutralText),
                ),
              ),
              SizedBox(width: 14.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _displayName(context),
                      style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.w700),
                    ),
                    Text(member.role, style: TextStyle(color: Fw69Colors.neutralTextMuted)),
                    SizedBox(height: 6.h),
                    MemberStatusChip(status: member.status),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 16.h),
          _row('Location', member.location),
          _row('Assignment', member.assignmentCode, onTap: onOpenAssignment),
          _row('Phone', member.phone),
          if (!member.isYou) ...[
            SizedBox(height: 16.h),
            FilledButton.icon(
              onPressed: () => mockTelCall(context, member.phone),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF15803D),
                minimumSize: const Size(double.infinity, 48),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
              ),
              icon: const Icon(Icons.phone, color: Colors.white),
              label: Text(
                'Call ${member.name.split(' ').first}',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _row(String label, String value, {VoidCallback? onTap}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(label, style: TextStyle(fontSize: 12.sp, color: Fw69Colors.neutralTextMuted)),
          ),
          Expanded(
            child: onTap != null && value.startsWith('FW69')
                ? InkWell(
                    onTap: onTap,
                    child: Text(
                      value,
                      style: TextStyle(fontWeight: FontWeight.w600, decoration: TextDecoration.underline),
                    ),
                  )
                : Text(value, style: TextStyle(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}
