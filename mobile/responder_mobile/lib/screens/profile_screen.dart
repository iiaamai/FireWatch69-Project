import 'package:flutter/material.dart';

import '../fw_screen.dart';


import '../app.dart';
import '../constants.dart';
import '../state/responder_app_state.dart';
import '../data/seed_data.dart';
import '../models/models.dart';
import '../widgets/fw_widgets.dart';
import '../widgets/profile_form_sheet.dart';
import '../widgets/wait_splash.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  static TextStyle get _sectionLabel => TextStyle(
        fontSize: 11.sp,
        letterSpacing: 0.6,
        fontWeight: FontWeight.w600,
        color: Fw69Colors.neutralTextMuted,
      );

  @override
  Widget build(BuildContext context) {
    final state = ResponderScope.of(context);
    final p = state.profile;

    return Scaffold(
      backgroundColor: Fw69Colors.neutralBg,
      appBar: AppBar(
        toolbarHeight: fw69AppBarHeight,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              p.badge,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    letterSpacing: 0.6,
                    fontWeight: FontWeight.w600,
                    color: Fw69Colors.neutralTextMuted,
                  ),
            ),
            SizedBox(height: 2.h),
            Text(
              'Profile',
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
          _ProfileCard(profile: p, state: state),
          SizedBox(height: 20.h),
          Text('PERMISSIONS', style: _sectionLabel),
          SizedBox(height: 8.h),
          const _PermissionsCard(),
          SizedBox(height: 20.h),
          Text('TEAM INCIDENT HISTORY', style: _sectionLabel),
          SizedBox(height: 8.h),
          _HistoryCard(state: state),
          SizedBox(height: 20.h),
          OutlinedButton.icon(
            onPressed: () => _confirmSignOut(context, state),
            style: OutlinedButton.styleFrom(
              foregroundColor: Fw69Colors.primary,
              side: const BorderSide(color: Fw69Colors.primary),
              minimumSize: const Size(double.infinity, 48),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
            ),
            icon: Icon(Icons.logout, size: 20.sp),
            label: Text('Sign out', style: TextStyle(fontWeight: FontWeight.w600)),
          ),
          SizedBox(height: 16.h),
          Text(
            'FireWatch 69 Responder · ${p.email}',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11.sp, color: Fw69Colors.neutralTextMuted),
          ),
        ],
      ),
    );
  }

  static Future<void> _confirmSignOut(BuildContext context, ResponderAppState state) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Sign out?'),
        content: Text('You will stop receiving assignments until you sign in again.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text('Sign out')),
        ],
      ),
    );
    if (ok == true && context.mounted) state.signOut();
  }

  static Future<void> _editProfile(BuildContext context, ResponderAppState state, ResponderProfile p) async {
    final result = await ProfileFormSheet.showEditProfile(
      context,
      fullName: p.fullName,
      email: p.email,
      phone: p.phone,
    );
    if (result == null || !context.mounted) return;
    final err = await runWithWaitSplash(
      context: context,
      status: 'Saving…',
      action: () => state.saveProfileFields(fullName: result.fullName, phone: result.phone),
    );
    if (!context.mounted) return;
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile updated')));
    }
  }

  static Future<void> _changePassword(BuildContext context, ResponderAppState state) async {
    final password = await ProfileFormSheet.showChangePassword(context);
    if (password == null || !context.mounted) return;
    final err = await runWithWaitSplash(
      context: context,
      status: 'Saving…',
      action: () => state.changePassword(password),
    );
    if (!context.mounted) return;
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Password updated')));
    }
  }

  static void _mockSnack(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.profile, required this.state});

  final ResponderProfile profile;
  final ResponderAppState state;

  @override
  Widget build(BuildContext context) {
    final initials = profile.fullName.split(' ').map((p) => p.isNotEmpty ? p[0] : '').take(2).join();

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16.w, 20.h, 16.w, 16.h),
        child: Column(
          children: [
            GestureDetector(
              onTap: () => ProfileScreen._mockSnack(
                context,
                'This isn\'t available yet. Please try again later.',
              ),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  CircleAvatar(
                  radius: 40,
                  backgroundColor: Fw69Colors.neutralBg,
                  child: Text(
                    initials,
                    style: TextStyle(fontSize: 22.sp, fontWeight: FontWeight.w700, color: Fw69Colors.neutralText),
                  ),
                ),
                Positioned(
                  right: -2,
                  bottom: -2,
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: Fw69Colors.neutralText,
                      shape: BoxShape.circle,
                      border: Border.all(color: Fw69Colors.neutralSurface, width: 2),
                    ),
                    child: Icon(Icons.photo_camera_outlined, color: Colors.white, size: 16.sp),
                  ),
                ),
                ],
              ),
            ),
            SizedBox(height: 12.h),
            Text(
              '${profile.rank} ${profile.fullName}',
              style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.w800, color: Fw69Colors.neutralText),
            ),
            SizedBox(height: 2.h),
            Text(profile.position, style: TextStyle(color: Fw69Colors.neutralTextMuted)),
            SizedBox(height: 10.h),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
              decoration: BoxDecoration(
                color: Fw69Colors.teamAvailableBg,
                border: Border.all(color: Fw69Colors.teamAvailableBorder),
                borderRadius: BorderRadius.circular(20.r),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.check_circle, size: 16, color: Fw69Colors.teamAvailableText),
                  SizedBox(width: 6.w),
                  Text(
                    'Active · On duty',
                    style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w600, color: Fw69Colors.teamAvailableText),
                  ),
                ],
              ),
            ),
            SizedBox(height: 20.h),
            _detailRow('Department', profile.department),
            _detailRow('Station', profile.station),
            _detailRow('Assigned team', profile.team),
            SizedBox(height: 16.h),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => ProfileScreen._editProfile(context, state, profile),
                    icon: Icon(Icons.edit_outlined, size: 18.sp),
                    label: Text('Edit profile'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Fw69Colors.neutralText,
                      side: const BorderSide(color: Fw69Colors.neutralBorder),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                    ),
                  ),
                ),
                SizedBox(width: 10.w),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => ProfileScreen._changePassword(context, state),
                    icon: Icon(Icons.key_outlined, size: 18.sp),
                    label: Text('Password'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Fw69Colors.neutralText,
                      side: const BorderSide(color: Fw69Colors.neutralBorder),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(label, style: TextStyle(fontSize: 13.sp, color: Fw69Colors.neutralTextMuted)),
          ),
          Expanded(
            child: Text(value, style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w600, color: Fw69Colors.neutralText)),
          ),
        ],
      ),
    );
  }
}

class _PermissionsCard extends StatelessWidget {
  const _PermissionsCard();

  static const _items = [
    _PermissionItem(
      id: 'gps',
      title: 'Location / GPS',
      description: 'Required to receive dispatch assignments and show your position to command.',
      usedFor: 'Dispatch · Map · ETA',
      showRequiredBadge: true,
    ),
    _PermissionItem(
      id: 'live_location',
      title: 'Live location sharing',
      description: 'While FireWatch is open and you have an active assignment, shares your position with command and the registered resident who reported that incident. Sharing stops when the assignment ends or you sign out.',
      usedFor: 'Active incident · Command · Report owner',
      showRequiredBadge: true,
    ),
    _PermissionItem(
      id: 'push',
      title: 'Push notifications',
      description: 'Alerts you to new assignments, severity changes, and team messages.',
      usedFor: 'Assignments · Alerts',
      showRequiredBadge: true,
    ),
    _PermissionItem(
      id: 'camera',
      title: 'Camera',
      description: 'Capture scene photos and video for incident documentation.',
      usedFor: 'Status updates · Evidence',
      showRequiredBadge: false,
    ),
    _PermissionItem(
      id: 'status_updates',
      title: 'Incident status updates',
      description: 'Granted by your station. Allows you to change incident status and request reinforcements.',
      usedFor: 'Status updates · Reinforcements',
      showRequiredBadge: false,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final state = ResponderScope.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < _items.length; i++) ...[
            _PermissionRow(
              item: _items[i],
              value: _items[i].id == 'push' ? !state.pushPermissionDenied : state.profilePermission(_items[i].id),
              onChanged: _items[i].id == 'push' ? null : (v) {
                state.setProfilePermission(_items[i].id, v);
                ProfileScreen._mockSnack(
                  context,
                  '${_items[i].title} ${v ? 'enabled' : 'disabled'}.',
                );
              },
            ),
            if (i < _items.length - 1) Divider(height: 1.h, color: Fw69Colors.neutralDivider),
          ],
        ],
      ),
    );
  }
}

class _PermissionItem {
  const _PermissionItem({
    required this.id,
    required this.title,
    required this.description,
    required this.usedFor,
    required this.showRequiredBadge,
  });

  final String id;
  final String title;
  final String description;
  final String usedFor;
  final bool showRequiredBadge;
}

class _PermissionRow extends StatelessWidget {
  const _PermissionRow({required this.item, required this.value, required this.onChanged});

  final _PermissionItem item;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(14.w, 14.h, 8.w, 14.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(item.title, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.sp)),
                    if (item.showRequiredBadge)
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                        decoration: BoxDecoration(
                          color: Fw69Colors.teamDispatchedBg,
                          borderRadius: BorderRadius.circular(4.r),
                        ),
                        child: Text(
                          'REQUIRED',
                          style: TextStyle(
                            fontSize: 9.sp,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.4,
                            color: Fw69Colors.teamDispatchedText,
                          ),
                        ),
                      ),
                  ],
                ),
                SizedBox(height: 6.h),
                Text(item.description, style: TextStyle(fontSize: 12.sp, color: Fw69Colors.neutralTextMuted, height: 1.35)),
                SizedBox(height: 4.h),
                Text('Used for: ${item.usedFor}', style: TextStyle(fontSize: 11.sp, color: Fw69Colors.neutralTextMuted)),
              ],
            ),
          ),
          Switch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.state});

  final ResponderAppState state;

  @override
  Widget build(BuildContext context) {
    final rows = profileIncidentHistory;

    if (rows.isEmpty) {
      return Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: EdgeInsets.all(16.w),
          child: Text('No team incident history yet.', style: TextStyle(color: Fw69Colors.neutralTextMuted)),
        ),
      );
    }

    return Card(
      margin: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            _HistoryRow(meta: rows[i], state: state),
            if (i < rows.length - 1) Divider(height: 1.h, color: Fw69Colors.neutralDivider),
          ],
        ],
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.meta, required this.state});

  final ProfileHistoryMeta meta;
  final ResponderAppState state;

  AssignedIncident? _incident() {
    for (final i in state.incidents) {
      if (i.incidentCode == meta.incidentCode) return i;
    }
    return null;
  }

  String _phaseLabel(IncidentStatus status) {
    if (status.isComplete) return 'Completed';
    if (status.isOnSceneBucket) return 'On scene';
    return 'En route';
  }

  @override
  Widget build(BuildContext context) {
    final incident = _incident();
    final address = incident != null ? shortAddress(incident.addressText) : 'Record not loaded';
    final status = incident?.status ?? IncidentStatus.closed;

    return InkWell(
      onTap: incident == null ? null : () => state.openIncident(incident.id),
      child: Padding(
        padding: EdgeInsets.fromLTRB(16.w, 14.h, 8.w, 14.h),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          meta.incidentCode,
                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.sp, color: Fw69Colors.neutralText),
                        ),
                      ),
                      Text(
                        meta.dateLabel,
                        style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w500, color: Fw69Colors.neutralTextMuted),
                      ),
                    ],
                  ),
                  SizedBox(height: 6.h),
                  Text(
                    address,
                    style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w600, color: Fw69Colors.neutralText, height: 1.25),
                  ),
                  SizedBox(height: 10.h),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (incident != null) StatusChip(status: status),
                      Text(_phaseLabel(status), style: TextStyle(fontSize: 12.sp, color: Fw69Colors.neutralTextMuted)),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.timer_outlined, size: 14, color: Fw69Colors.neutralTextMuted),
                          SizedBox(width: 4.w),
                          Text(
                            '${meta.responseMin} min response',
                            style: TextStyle(fontSize: 12.sp, color: Fw69Colors.neutralTextMuted),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              icon: Icon(Icons.chevron_right, color: Fw69Colors.neutralTextMuted, size: 22.sp),
              onPressed: incident == null ? null : () => state.openIncident(incident.id),
            ),
          ],
        ),
      ),
    );
  }
}
