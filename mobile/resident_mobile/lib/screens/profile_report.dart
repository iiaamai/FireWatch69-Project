import 'dart:async';

import 'package:flutter/material.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:permission_handler/permission_handler.dart';

import '../fw_screen.dart';

import '../constants.dart';
import '../config/map_bounds.dart';
import '../models/models.dart';
import '../models/incident_point.dart';
import '../services/sos_location.dart';
import '../services/incident_api_service.dart';
import '../state/resident_app_state.dart';
import '../utils/form_field_errors.dart';
import '../widgets/fw_widgets.dart';
import '../widgets/manila_map.dart';
import '../widgets/location_picker.dart';
import '../widgets/profile_form_sheet.dart';
import '../widgets/wait_splash.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _location = true;

  Future<void> _editProfile(
    BuildContext context,
    ResidentAppState app,
    ResidentProfile p,
  ) async {
    if (app.isGuest) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Sign in with a resident account to edit your profile.',
          ),
          duration: Duration(seconds: 10),
        ),
      );
      return;
    }
    final result = await ProfileFormSheet.showEditProfile(
      context,
      fullName: p.fullName,
      email: p.email,
      phone: p.phone,
      address: p.address,
    );
    if (result == null || !context.mounted) return;
    final err = await runWithWaitSplash(
      context: context,
      status: 'Saving…',
      action: () => app.saveProfile(
        fullName: result.fullName,
        phone: result.phone,
        address: result.address,
      ),
    );
    if (!context.mounted) return;
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err), duration: const Duration(seconds: 10)),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profile updated'),
          duration: Duration(seconds: 10),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = ResidentScope.of(context);
    final p = app.profile;
    final total = app.myReports.length;
    final active = app.myReports.where((i) => i.status.isActive).length;

    return ListView(
      padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, fw69NavClearance),
      children: [
        _ProfileIdentityCard(
          profile: p,
          canEdit: app.isVerified,
          onEdit: () => _editProfile(context, app, p),
        ),
        SizedBox(height: 16.h),
        Material(
          color: Fw69Colors.neutralSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.r),
            side: const BorderSide(color: Fw69Colors.neutralBorder),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => app.goTab(const AppRoute.reports()),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
              child: Row(
                children: [
                  Container(
                    width: 40.w,
                    height: 40.h,
                    decoration: BoxDecoration(
                      color: Fw69Colors.neutralBg,
                      borderRadius: BorderRadius.circular(10.r),
                      border: Border.all(color: Fw69Colors.neutralBorder),
                    ),
                    child: Icon(
                      Icons.assignment_outlined,
                      size: 22.sp,
                      color: Fw69Colors.neutralText,
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'My reports',
                          style: TextStyle(
                            fontSize: 15.sp,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: 2.h),
                        Text(
                          '$total reports · $active active',
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: Fw69Colors.neutralTextMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right,
                    size: 22.sp,
                    color: Fw69Colors.neutralTextMuted,
                  ),
                ],
              ),
            ),
          ),
        ),
        SizedBox(height: 24.h),
        Text(
          'Manage permissions',
          style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w800),
        ),
        SizedBox(height: 4.h),
        Text(
          'These keep fire reporting fast. You can change them anytime.',
          style: TextStyle(
            fontSize: 13.sp,
            color: Fw69Colors.neutralTextMuted,
            height: 1.35,
          ),
        ),
        SizedBox(height: 12.h),
        Material(
          color: Fw69Colors.neutralSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.r),
            side: const BorderSide(color: Fw69Colors.neutralBorder),
          ),
          child: Column(
            children: [
              _ProfilePermissionRow(
                icon: Icons.location_on_outlined,
                title: 'Location (GPS)',
                subtitle: 'Used when you report a fire and to help find evacuation centers near you.',
                value: _location,
                onChanged: (v) => setState(() => _location = v),
              ),
              const Divider(height: 1, color: Fw69Colors.neutralBorder),
              _ProfilePermissionRow(
                icon: Icons.notifications_outlined,
                title: 'Notifications',
                subtitle: 'Required for report and response alerts. If Android blocks alerts, enable FireWatch notifications in device settings.',
                value: !app.pushPermissionDenied,
                onChanged: null,
              ),
              const Divider(height: 1, color: Fw69Colors.neutralBorder),
              _ProfilePermissionRow(
                icon: Icons.local_fire_department_outlined,
                title: 'Nearby fire alerts',
                subtitle: 'Optional: while FireWatch is open, share a fresh location to hear about active fires within 1 km. Sharing stops when you leave the app.',
                value: app.nearbyAlertsEnabled,
                onChanged: app.setNearbyAlertsEnabled,
              ),
              const Divider(height: 1, color: Fw69Colors.neutralBorder),
              _ProfilePermissionRow(
                icon: Icons.videocam_outlined,
                title: 'Camera & microphone',
                subtitle: app.sosCameraEnabled
                    ? 'Needed to stream live video to responders when you send an SOS.'
                    : 'SOS will send a report without live video until you turn this on.',
                value: app.sosCameraEnabled,
                onChanged: (v) async {
                  final granted = await app.updateSosCameraEnabled(v);
                  if (v && !granted && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Camera permission is required for live SOS video.',
                        ),
                        duration: Duration(seconds: 10),
                      ),
                    );
                  }
                },
              ),
            ],
          ),
        ),
        SizedBox(height: 24.h),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () => _confirmSignOut(context, app),
            icon: Icon(Icons.logout, size: 20.sp),
            label: Text(
              'Sign out',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            style: OutlinedButton.styleFrom(
              foregroundColor: Fw69Colors.alertCriticalText,
              side: const BorderSide(color: Fw69Colors.alertCriticalBorder),
              minimumSize: Size.fromHeight(48.h),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12.r),
              ),
            ),
          ),
        ),
        SizedBox(height: 20.h),
        Text(
          'FireWatch 69 · ${p.email}',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11.sp, color: Fw69Colors.neutralTextMuted),
        ),
      ],
    );
  }

  Future<void> _confirmSignOut(
    BuildContext context,
    ResidentAppState app,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text(
          'You will need to sign in again to view your saved reports.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) app.signOut();
  }
}

String _profileInitials(String fullName) {
  final parts = fullName.trim().split(RegExp(r'\s+'));
  if (parts.isEmpty) return '?';
  if (parts.length == 1) {
    final s = parts.first;
    return s.isEmpty ? '?' : s.substring(0, 1).toUpperCase();
  }
  return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
}

class _ProfileIdentityCard extends StatelessWidget {
  const _ProfileIdentityCard({
    required this.profile,
    required this.canEdit,
    required this.onEdit,
  });

  final ResidentProfile profile;
  final bool canEdit;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Fw69Colors.neutralSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16.r),
        side: const BorderSide(color: Fw69Colors.neutralBorder),
      ),
      child: Padding(
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: canEdit ? onEdit : null,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      CircleAvatar(
                        radius: 36.r,
                        backgroundColor: Fw69Colors.neutralBg,
                        child: Text(
                          _profileInitials(profile.fullName),
                          style: TextStyle(
                            fontSize: 22.sp,
                            fontWeight: FontWeight.w800,
                            color: Fw69Colors.neutralText,
                          ),
                        ),
                      ),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          width: 28.w,
                          height: 28.h,
                          decoration: const BoxDecoration(
                            color: Fw69Colors.neutralActive,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.photo_camera_outlined,
                            size: 14.sp,
                            color: Fw69Colors.neutralOnDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 14.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        profile.fullName,
                        style: TextStyle(
                          fontSize: 18.sp,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 8.h),
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 8.w,
                          vertical: 4.h,
                        ),
                        decoration: BoxDecoration(
                          color: Fw69Colors.teamAvailableBg,
                          border: Border.all(
                            color: Fw69Colors.teamAvailableBorder,
                          ),
                          borderRadius: BorderRadius.circular(6.r),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.verified_user_outlined,
                              size: 14.sp,
                              color: Fw69Colors.teamAvailableText,
                            ),
                            SizedBox(width: 4.w),
                            Flexible(
                              child: Text(
                                'Verified resident · since ${profile.verifiedSince}',
                                style: TextStyle(
                                  fontSize: 11.sp,
                                  fontWeight: FontWeight.w600,
                                  color: Fw69Colors.teamAvailableText,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Padding(
              padding: EdgeInsets.symmetric(vertical: 16.h),
              child: const Divider(height: 1, color: Fw69Colors.neutralBorder),
            ),
            _ProfileContactRow(icon: Icons.phone_outlined, text: profile.phone),
            SizedBox(height: 12.h),
            _ProfileContactRow(icon: Icons.mail_outline, text: profile.email),
            SizedBox(height: 12.h),
            _ProfileContactRow(
              icon: Icons.place_outlined,
              text: profile.address,
            ),
            SizedBox(height: 16.h),
            if (canEdit)
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: onEdit,
                  icon: Icon(Icons.edit_outlined, size: 18.sp),
                  label: Text(
                    'Edit profile',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  style: OutlinedButton.styleFrom(
                    minimumSize: Size.fromHeight(48.h),
                    side: const BorderSide(color: Fw69Colors.neutralBorder),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ProfileContactRow extends StatelessWidget {
  const _ProfileContactRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18.sp, color: Fw69Colors.neutralTextMuted),
        SizedBox(width: 10.w),
        Expanded(
          child: Text(text, style: TextStyle(fontSize: 14.sp, height: 1.35)),
        ),
      ],
    );
  }
}

class _ProfilePermissionRow extends StatelessWidget {
  const _ProfilePermissionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16.w, 12.h, 12.w, 12.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40.w,
            height: 40.h,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Fw69Colors.neutralBg,
              border: Border.all(color: Fw69Colors.neutralBorder),
            ),
            child: Icon(icon, size: 20.sp, color: Fw69Colors.neutralText),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: Fw69Colors.neutralTextMuted,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeTrackColor: Fw69Colors.neutralActive,
            activeThumbColor: Fw69Colors.neutralOnDark,
            inactiveThumbColor: Fw69Colors.neutralSurface,
            inactiveTrackColor: Fw69Colors.neutralBorder,
          ),
        ],
      ),
    );
  }
}

class ReportFireScreen extends StatefulWidget {
  const ReportFireScreen({super.key});

  @override
  State<ReportFireScreen> createState() => _ReportFireScreenState();
}

class _ReportFireScreenState extends State<ReportFireScreen> {
  String _step = 'locating';
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _notes = TextEditingController();
  bool _touched = false;
  DateTime? _confirmShownAt;
  bool _sending = false;
  String? _deliveryProblem;
  Incident? _receipt;
  IncidentPoint? _mapPoint;
  bool _approximateLocation = false;
  String _pickedAddress = '';
  IncidentPoint? _initialFocus;
  String _locationHint = 'Search or adjust the incident location.';

  @override
  void initState() {
    super.initState();
    unawaited(_locate());
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _locate() async {
    final fix = await currentSosLocation();
    if (!mounted || _step != 'locating') return;
    final usable =
        fix != null &&
        fix.accuracyMeters <= 50 &&
        pointWithinMapBounds(fix.point, configuredMapBounds);
    final canFrame =
        fix != null && pointWithinMapBounds(fix.point, configuredMapBounds);
    setState(() {
      _initialFocus = canFrame ? fix.point : null;
      _mapPoint = canFrame ? fix.point : null;
      _approximateLocation = canFrame && !usable;
      _locationHint = fix == null
          ? (hasMapboxPublicToken
                ? 'Current location unavailable. Search or adjust the location manually.'
                : 'Current location and manual pin placement are unavailable. If you are in immediate danger, contact local emergency services.')
          : !canFrame
          ? 'Current location is outside the service area. Search or adjust the location.'
          : _approximateLocation
          ? 'Approximate GPS location. Check the pin or search to adjust it.'
          : 'Pin set near your current location. Use the picker to adjust it.';
      _step = 'confirm';
      _confirmShownAt = DateTime.now();
    });
  }

  void _finishVideo(ResidentAppState app) {
    setState(() => _step = 'sent');
  }

  @override
  Widget build(BuildContext context) {
    final app = ResidentScope.of(context);
    final point = _mapPoint;
    return PopScope(
      canPop: !_sending,
      child: switch (_step) {
        'locating' => _ReportLocatingStep(onCancel: app.back),
        'confirm' => _ReportConfirmStep(
          app: app,
          confirmAt: _confirmShownAt ?? DateTime.now(),
          nameController: _name,
          phoneController: _phone,
          notesController: _notes,
          touched: _touched,
          sending: _sending,
          deliveryUnconfirmed: _deliveryProblem != null,
          mapPoint: _mapPoint,
          mapFocus: _initialFocus,
          locationHint: _locationHint,
          onEditLocation: () async {
            final picked = await FireWatchLocationPicker.open(
              context,
              point: _mapPoint,
              address: _pickedAddress,
              allowCoordinatesOnly: true,
              pin: LocationPickerPin.fire,
            );
            if (!mounted || picked == null) return;
            setState(() {
              _mapPoint = picked.point;
              _approximateLocation = false;
              _initialFocus = picked.point;
              _pickedAddress = picked.address;
              _locationHint = picked.address;
            });
          },
          onClose: _sending ? null : app.back,
          onConfirm: _sending || _deliveryProblem != null || point == null
              ? null
              : () async {
                  final point = _mapPoint;
                  if (_sending || _deliveryProblem != null || point == null)
                    return;
                  final guest = app.isGuest;
                  final digits = _phone.text.replaceAll(RegExp(r'\D'), '');
                  final nameError = guest
                      ? requiredNameError(_name.text)
                      : null;
                  final phoneError = guest
                      ? requiredPhoneError(_phone.text)
                      : null;
                  setState(() => _touched = true);
                  if (nameError != null || phoneError != null) return;

                  setState(() => _sending = true);
                  final result = await app.startReport(
                    ReportDraft(
                      location: _pickedAddress.trim(),
                      mapPoint: point,
                      reporterName: guest
                          ? _name.text.trim()
                          : app.profile.fullName,
                      reporterPhone: guest
                          ? digits
                          : app.profile.phone.replaceAll(RegExp(r'\D'), ''),
                      notes: _notes.text,
                    ),
                  );
                  if (!mounted) return;
                  final receipt = result.receipt;
                  setState(() {
                    _sending = false;
                    if (receipt != null) {
                      _receipt = receipt;
                      _step = app.canOpenSosVideo ? 'video' : 'sent';
                    } else if (result.unconfirmed) {
                      _deliveryProblem = result.error;
                    }
                  });
                  if (receipt == null &&
                      !result.unconfirmed &&
                      result.error != null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(result.error!),
                        duration: const Duration(seconds: 10),
                      ),
                    );
                  }
                },
          onCancel: _sending ? null : app.back,
          deliveryProblem: _deliveryProblem,
        ),
        'video' => _ReportLiveVideoStep(
          incidentCode: _receipt?.incidentCode ?? '',
          requestToken: app.requestMyLiveToken,
          onEndVideo: () => _finishVideo(app),
        ),
        _ => _ReportSentStep(app: app, receipt: _receipt),
      },
    );
  }
}

class _ReportLocatingStep extends StatelessWidget {
  const _ReportLocatingStep({required this.onCancel});

  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Fw69Colors.neutralBg,
      child: Center(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 32.w),
          child: Material(
            color: Fw69Colors.neutralSurface,
            elevation: 2,
            shadowColor: Colors.black.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(20.r),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 28.w, vertical: 32.h),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 48.w,
                    height: 48.w,
                    child: CircularProgressIndicator(
                      strokeWidth: 3.w,
                      color: Fw69Colors.primary,
                    ),
                  ),
                  SizedBox(height: 20.h),
                  Text(
                    'Getting your location…',
                    style: TextStyle(
                      fontSize: 18.sp,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(height: 8.h),
                  Text(
                    'Approximate responder location for Barangay 69.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14.sp,
                      color: Fw69Colors.neutralTextMuted,
                      height: 1.4,
                    ),
                  ),
                  SizedBox(height: 20.h),
                  TextButton(onPressed: onCancel, child: Text('Cancel')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ReportConfirmStep extends StatelessWidget {
  const _ReportConfirmStep({
    required this.app,
    required this.confirmAt,
    required this.nameController,
    required this.phoneController,
    required this.notesController,
    required this.touched,
    required this.onClose,
    required this.onConfirm,
    required this.sending,
    required this.deliveryUnconfirmed,
    required this.mapPoint,
    required this.mapFocus,
    required this.locationHint,
    required this.onEditLocation,
    required this.deliveryProblem,
    required this.onCancel,
  });

  final ResidentAppState app;
  final DateTime confirmAt;
  final TextEditingController nameController;
  final TextEditingController phoneController;
  final TextEditingController notesController;
  final bool touched;
  final VoidCallback? onClose;
  final VoidCallback? onConfirm;
  final VoidCallback? onCancel;
  final bool sending;
  final bool deliveryUnconfirmed;
  final IncidentPoint? mapPoint;
  final IncidentPoint? mapFocus;
  final String locationHint;
  final VoidCallback onEditLocation;
  final String? deliveryProblem;

  @override
  Widget build(BuildContext context) {
    final guest = app.isGuest;
    final nameError = guest && touched
        ? requiredNameError(nameController.text)
        : null;
    final phoneError = guest && touched
        ? requiredPhoneError(phoneController.text)
        : null;
    final reportedStamp = _reportConfirmStamp(confirmAt);

    return ColoredBox(
      color: Fw69Colors.neutralSurface,
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 16.h),
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _FireIncidentPill(),
                    const Spacer(),
                    _ReportCloseButton(onPressed: onClose),
                  ],
                ),
                SizedBox(height: 16.h),
                Text(
                  'Report Fire Incident?',
                  style: TextStyle(
                    fontSize: 26.sp,
                    fontWeight: FontWeight.w800,
                    height: 1.15,
                  ),
                ),
                SizedBox(height: 16.h),
                _ReportLocationMapCard(point: mapPoint, focus: mapFocus),
                TextButton.icon(
                  onPressed: onEditLocation,
                  icon: const Icon(Icons.edit_location_alt_outlined),
                  label: const Text('Search or adjust location'),
                ),
                SizedBox(height: 14.h),
                Padding(
                  padding: EdgeInsets.only(top: 8.h),
                  child: Text(
                    locationHint,
                    style: const TextStyle(color: Fw69Colors.neutralTextMuted),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 14.h),
                  child: const Divider(
                    height: 1,
                    color: Fw69Colors.neutralBorder,
                  ),
                ),
                Row(
                  children: [
                    Icon(
                      Icons.event_outlined,
                      size: 20.sp,
                      color: Fw69Colors.neutralTextMuted,
                    ),
                    SizedBox(width: 10.w),
                    Text(
                      reportedStamp,
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: Fw69Colors.neutralTextMuted,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 16.h),
                _ReportCameraInfoBox(),
                if (!guest) ...[
                  SizedBox(height: 16.h),
                  _ReportReporterCard(profile: app.profile),
                ],
                if (guest) ...[
                  SizedBox(height: 20.h),
                  Text(
                    'Your details',
                    style: TextStyle(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(height: 10.h),
                  TextField(
                    controller: nameController,
                    decoration: InputDecoration(
                      labelText: 'Name or display name',
                      errorText: nameError,
                    ),
                  ),
                  SizedBox(height: 8.h),
                  TextField(
                    controller: phoneController,
                    decoration: InputDecoration(
                      labelText: 'Mobile number',
                      hintText: '09XX XXX XXXX',
                      errorText: phoneError,
                    ),
                  ),
                  SizedBox(height: 8.h),
                  TextField(
                    controller: notesController,
                    decoration: const InputDecoration(
                      labelText: 'Landmark or details (optional)',
                    ),
                    maxLines: 2,
                  ),
                ],
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(20.w, 8.h, 20.w, 20.h),
            child: Column(
              children: [
                FilledButton.icon(
                  onPressed: onConfirm,
                  icon: Icon(Icons.send, size: 20.sp),
                  label: Text(
                    sending
                        ? 'Sending SOS...'
                        : (deliveryUnconfirmed
                              ? 'Delivery unconfirmed'
                              : 'Confirm + Send SOS'),
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 16.sp,
                    ),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: Fw69Colors.primary,
                    minimumSize: Size.fromHeight(52.h),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                  ),
                ),
                if (deliveryProblem != null)
                  Semantics(
                    liveRegion: true,
                    child: Text(deliveryProblem!, textAlign: TextAlign.center),
                  ),
                TextButton(
                  onPressed: onCancel,
                  child: Text(deliveryUnconfirmed ? 'Back' : 'Cancel'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportLiveVideoStep extends StatefulWidget {
  const _ReportLiveVideoStep({
    required this.incidentCode,
    required this.requestToken,
    required this.onEndVideo,
  });

  final String incidentCode;
  final Future<LiveAccess> Function() requestToken;
  final VoidCallback onEndVideo;

  @override
  State<_ReportLiveVideoStep> createState() => _ReportLiveVideoStepState();
}

class _ReportLiveVideoStepState extends State<_ReportLiveVideoStep> {
  int _elapsedSec = 0;
  Timer? _timer;
  Room? _room;
  EventsListener<RoomEvent>? _roomListener;
  List<MediaDevice> _cameras = [];
  MediaDevice? _selectedCamera;
  LocalVideoTrack? _videoTrack;
  bool _cameraReady = false;
  bool _cameraLoading = true;
  String? _cameraError;
  bool _micEnabled = false;
  bool _ending = false;
  bool _controlsMinimized = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _elapsedSec++);
    });
    unawaited(_startStream());
  }

  @override
  void dispose() {
    _timer?.cancel();
    unawaited(_releaseRoom());
    super.dispose();
  }

  Future<void> _startStream() async {
    final cameraStatus = await Permission.camera.request();
    final micStatus = await Permission.microphone.request();
    if (!cameraStatus.isGranted) {
      if (!mounted) return;
      setState(() {
        _cameraLoading = false;
        _cameraError = 'Camera permission is required to stream your report.';
      });
      return;
    }
    Room? room;
    try {
      final access = await widget.requestToken();
      if (!mounted) return;
      room = Room();
      _room = room;
      _roomListener = room.createListener()
        ..on<RoomReconnectingEvent>((_) {
          if (mounted) {
            setState(() {
              _cameraReady = false;
              _cameraError = 'Reconnecting live video…';
            });
          }
        })
        ..on<RoomReconnectedEvent>((_) {
          if (mounted) {
            setState(() {
              _cameraReady = true;
              _cameraError = null;
            });
          }
        })
        ..on<RoomDisconnectedEvent>((_) {
          if (mounted && !_ending) {
            setState(() {
              _cameraReady = false;
              _cameraError = 'Live video disconnected. Your SOS report is still submitted.';
            });
          }
        });
      await room.connect(access.url, access.token);
      if (!mounted) return;
      final publication = await room.localParticipant?.setCameraEnabled(
        true,
        cameraCaptureOptions: const CameraCaptureOptions(
          cameraPosition: CameraPosition.back,
        ),
      );
      if (!mounted) return;
      final track = publication?.track;
      if (track is! LocalVideoTrack)
        throw StateError('Camera track unavailable');
      if (micStatus.isGranted) {
        try {
          await room.localParticipant?.setMicrophoneEnabled(true);
          _micEnabled = true;
        } catch (_) {
          // Video remains available when microphone capture fails.
        }
      }
      _cameras = await Hardware.instance.videoInputs();
      _selectedCamera = Hardware.instance.selectedVideoInput;
      if (!mounted) return;
      setState(() {
        _videoTrack = track;
        _cameraReady = true;
        _cameraLoading = false;
        _cameraError = null;
      });
    } catch (_) {
      await _releaseRoom();
      if (!mounted) return;
      setState(() {
        _cameraLoading = false;
        _cameraError = 'Could not start live video. Your report was sent. Check your connection or end video to continue.';
      });
    }
  }

  Future<void> _releaseRoom() async {
    final listener = _roomListener;
    _roomListener = null;
    try {
      await listener?.dispose();
    } catch (_) {
      // Continue releasing the room if listener cleanup fails.
    }
    final room = _room;
    _room = null;
    _videoTrack = null;
    if (room == null) return;
    try {
      await room.disconnect();
    } catch (_) {
      // A failed disconnect must not trap the user on the video step.
    }
    try {
      await room.dispose();
    } catch (_) {
      // The room may already have been disposed after a connection failure.
    }
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2 || _cameraLoading) return;
    final room = _room;
    if (room == null) return;
    final index = _cameras.indexWhere(
      (camera) => camera.deviceId == _selectedCamera?.deviceId,
    );
    final next = _cameras[(index + 1) % _cameras.length];
    try {
      await room.setVideoInputDevice(next);
      _selectedCamera = next;
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _cameraError = 'Could not switch camera.';
      });
    }
  }

  Future<void> _endVideo() async {
    if (_ending) return;
    _ending = true;
    await _releaseRoom();
    if (mounted) widget.onEndVideo();
  }

  Future<void> _toggleMicrophone() async {
    final room = _room;
    if (room == null) return;
    try {
      await room.localParticipant?.setMicrophoneEnabled(!_micEnabled);
      if (mounted) setState(() => _micEnabled = !_micEnabled);
    } catch (_) {
      if (mounted)
        setState(() => _cameraError = 'Could not change microphone state.');
    }
  }

  String _timerLabel() {
    final m = _elapsedSec ~/ 60;
    final s = _elapsedSec % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  Widget _cameraBackground() {
    if (_cameraReady && _videoTrack != null) {
      return ColoredBox(
        color: Colors.black,
        child: VideoTrackRenderer(_videoTrack!, fit: VideoViewFit.cover),
      );
    }
    if (_cameraLoading) {
      return ColoredBox(
        color: Fw69Colors.neutralBg,
        child: Center(
          child: CircularProgressIndicator(color: Fw69Colors.primary),
        ),
      );
    }
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1F2937), Color(0xFF4A2C2A), Color(0xFF1C1010)],
        ),
      ),
      child: Center(
        child: Icon(Icons.videocam_outlined, size: 72, color: Colors.white24),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        _cameraBackground(),
        if (_cameraError != null)
          Positioned(
            top: MediaQuery.paddingOf(context).top + 8.h,
            left: 16.w,
            right: 16.w,
            child: Material(
              color: Fw69Colors.alertCriticalBg,
              borderRadius: BorderRadius.circular(8.r),
              child: Padding(
                padding: EdgeInsets.all(10.w),
                child: Text(
                  _cameraError!,
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: Fw69Colors.alertCriticalText,
                  ),
                ),
              ),
            ),
          ),
        SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 10.w,
                              vertical: 5.h,
                            ),
                            decoration: BoxDecoration(
                              color: Fw69Colors.primary,
                              borderRadius: BorderRadius.circular(6.r),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6.w,
                                  height: 6.w,
                                  decoration: const BoxDecoration(
                                    color: Fw69Colors.neutralOnDark,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                SizedBox(width: 6.w),
                                Text(
                                  _cameraReady
                                      ? 'LIVE'
                                      : (_cameraError == null
                                            ? 'CONNECTING'
                                            : 'OFFLINE'),
                                  style: TextStyle(
                                    color: Fw69Colors.neutralOnDark,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12.sp,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(width: 8.w),
                          Text(
                            _timerLabel(),
                            style: TextStyle(
                              color: Fw69Colors.neutralOnDark,
                              fontWeight: FontWeight.w700,
                              fontSize: 14.sp,
                            ),
                          ),
                        ],
                      ),
                      if (!_controlsMinimized) ...[
                        SizedBox(height: 8.h),
                        Text(
                          'Report received by FireWatch',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Fw69Colors.neutralOnDark.withValues(
                              alpha: 0.9,
                            ),
                            fontSize: 13.sp,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                SizedBox(width: 8.w),
                Material(
                  color: Colors.black38,
                  shape: const CircleBorder(),
                  child: IconButton(
                    onPressed: _cameraReady
                        ? () => unawaited(_toggleMicrophone())
                        : null,
                    icon: Icon(
                      _micEnabled ? Icons.mic : Icons.mic_off,
                      color: Fw69Colors.neutralOnDark,
                      size: 22.sp,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 16.h),
              child: Material(
                color: Fw69Colors.neutralActive.withValues(alpha: 0.94),
                borderRadius: BorderRadius.circular(20.r),
                child: Padding(
                  padding: EdgeInsets.all(18.w),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_controlsMinimized) ...[
                        Row(
                          children: [
                            Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: 9.w,
                                vertical: 5.h,
                              ),
                              decoration: BoxDecoration(
                                color: _cameraReady
                                    ? Fw69Colors.primary
                                    : Colors.white24,
                                borderRadius: BorderRadius.circular(6.r),
                              ),
                              child: Text(
                                _cameraReady
                                    ? 'LIVE'
                                    : (_cameraError == null
                                          ? 'CONNECTING'
                                          : 'OFFLINE'),
                                style: TextStyle(
                                  color: Fw69Colors.neutralOnDark,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 11.sp,
                                ),
                              ),
                            ),
                            SizedBox(width: 8.w),
                            Text(
                              _timerLabel(),
                              style: TextStyle(
                                color: Fw69Colors.neutralOnDark,
                                fontSize: 12.sp,
                              ),
                            ),
                            const Spacer(),
                            IconButton(
                              tooltip: 'Expand live video controls',
                              onPressed: () =>
                                  setState(() => _controlsMinimized = false),
                              icon: Icon(
                                Icons.keyboard_arrow_up,
                                color: Fw69Colors.neutralOnDark,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 8.h),
                      ] else ...[
                        Row(
                          children: [
                            Icon(
                              Icons.check_circle,
                              size: 18.sp,
                              color: Fw69Colors.teamAvailableText,
                            ),
                            SizedBox(width: 6.w),
                            Text(
                              'SOS sent',
                              style: TextStyle(
                                color: Fw69Colors.neutralOnDark,
                                fontWeight: FontWeight.w700,
                                fontSize: 14.sp,
                              ),
                            ),
                            const Spacer(),
                            Flexible(
                              child: Text(
                                '#${widget.incidentCode}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Fw69Colors.neutralOnDark.withValues(
                                    alpha: 0.75,
                                  ),
                                  fontSize: 12.sp,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Minimize live video controls',
                              onPressed: () =>
                                  setState(() => _controlsMinimized = true),
                              icon: Icon(
                                Icons.keyboard_arrow_down,
                                color: Fw69Colors.neutralOnDark,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 12.h),
                        _ReportProgressSegments(currentIndex: 0),
                        SizedBox(height: 8.h),
                        Row(
                          children: [
                            Text(
                              '1/7 — Reported',
                              style: TextStyle(
                                color: Fw69Colors.neutralOnDark,
                                fontSize: 12.sp,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              'Next: Verified',
                              style: TextStyle(
                                color: Fw69Colors.neutralOnDark.withValues(
                                  alpha: 0.7,
                                ),
                                fontSize: 12.sp,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 14.h),
                        Text(
                          'Verifying your report…',
                          style: TextStyle(
                            color: Fw69Colors.neutralOnDark,
                            fontSize: 20.sp,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: 6.h),
                        Text(
                          _cameraReady
                              ? 'Live video is being shared with the barangay.'
                              : 'Your SOS report is submitted even if video is unavailable.',
                          style: TextStyle(
                            color: Fw69Colors.neutralOnDark.withValues(
                              alpha: 0.85,
                            ),
                            fontSize: 13.sp,
                            height: 1.35,
                          ),
                        ),
                        SizedBox(height: 8.h),
                        Text(
                          'Stay at a safe distance. Ending the video won\'t cancel your report.',
                          style: TextStyle(
                            color: Fw69Colors.neutralOnDark.withValues(
                              alpha: 0.55,
                            ),
                            fontSize: 12.sp,
                            height: 1.35,
                          ),
                        ),
                        SizedBox(height: 16.h),
                      ],
                      Row(
                        children: [
                          Material(
                            color: Colors.white.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12.r),
                            child: InkWell(
                              onTap: _cameraReady && _cameras.length > 1
                                  ? () => unawaited(_switchCamera())
                                  : null,
                              borderRadius: BorderRadius.circular(12.r),
                              child: SizedBox(
                                width: 52.w,
                                height: 52.w,
                                child: Icon(
                                  Icons.cameraswitch_outlined,
                                  color: Fw69Colors.neutralOnDark,
                                  size: 24.sp,
                                ),
                              ),
                            ),
                          ),
                          SizedBox(width: 12.w),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: () => unawaited(_endVideo()),
                              style: FilledButton.styleFrom(
                                backgroundColor: Fw69Colors.neutralSurface,
                                foregroundColor: Fw69Colors.primary,
                                minimumSize: Size.fromHeight(52.h),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12.r),
                                ),
                              ),
                              icon: Icon(
                                Icons.stop,
                                color: Fw69Colors.primary,
                                size: 20.sp,
                              ),
                              label: Text(
                                'End live video',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15.sp,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ReportSentStep extends StatelessWidget {
  const _ReportSentStep({required this.app, required this.receipt});

  final ResidentAppState app;
  final Incident? receipt;

  @override
  Widget build(BuildContext context) {
    final mine = receipt;
    return ColoredBox(
      color: Fw69Colors.neutralBg,
      child: ListView(
        padding: EdgeInsets.fromLTRB(20.w, 28.h, 20.w, 24.h),
        children: [
          Center(
            child: Container(
              width: 56.w,
              height: 56.w,
              decoration: const BoxDecoration(
                color: Fw69Colors.teamAvailableBg,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.check,
                size: 32.sp,
                color: Fw69Colors.teamAvailableText,
              ),
            ),
          ),
          SizedBox(height: 16.h),
          Text(
            app.useMock ? 'Demo report (not sent)' : 'Report received',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 22.sp, fontWeight: FontWeight.w800),
          ),
          SizedBox(height: 8.h),
          Text(
            app.useMock
                ? 'No real SOS was sent.'
                : 'FireWatch received your SOS. Check its status for updates.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14.sp,
              color: Fw69Colors.neutralTextMuted,
              height: 1.45,
            ),
          ),
          SizedBox(height: 20.h),
          if (mine != null)
            Material(
              color: Fw69Colors.neutralSurface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16.r),
                side: const BorderSide(color: Fw69Colors.neutralBorder),
              ),
              child: Column(
                children: [
                  _ReportSentRow(
                    label: 'Incident ID',
                    value: '#${mine.incidentCode}',
                  ),
                  const Divider(height: 1, color: Fw69Colors.neutralBorder),
                  _ReportSentRow(
                    label: 'Reported location',
                    value: mine.addressText,
                  ),
                  const Divider(height: 1, color: Fw69Colors.neutralBorder),
                  _ReportSentRow(
                    label: 'Reported time',
                    value:
                        '${mine.reportedDateLabel} · ${mine.reportedAtLabel}',
                  ),
                  const Divider(height: 1, color: Fw69Colors.neutralBorder),
                  _ReportSentRow(
                    label: 'Current status',
                    valueWidget: MyReportStatusChip(status: mine.status),
                  ),
                  if (mine.team != null) ...[
                    const Divider(height: 1, color: Fw69Colors.neutralBorder),
                    _ReportSentRow(
                      label: 'Response team',
                      value: mine.team!.name,
                    ),
                  ],
                  if (mine.hasVideo) ...[
                    const Divider(height: 1, color: Fw69Colors.neutralBorder),
                    const _ReportSentRow(
                      label: 'Live video',
                      value: 'Your live video',
                    ),
                  ],
                ],
              ),
            ),
          SizedBox(height: 24.h),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Fw69Colors.neutralActive,
              minimumSize: Size.fromHeight(48.h),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12.r),
              ),
            ),
            onPressed: () {
              if (app.isGuest) {
                app.goTab(const AppRoute.myReport());
              } else if (mine != null) {
                app.goTab(const AppRoute.home());
                app.navigate(AppRoute.detail(mine.id));
              }
            },
            child: Text(
              'View incident updates',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          TextButton(
            onPressed: () => app.goTab(const AppRoute.home()),
            child: Text('Back to home'),
          ),
        ],
      ),
    );
  }
}

class _FireIncidentPill extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
      decoration: BoxDecoration(
        color: Fw69Colors.alertCriticalBg,
        border: Border.all(color: Fw69Colors.alertCriticalBorder),
        borderRadius: BorderRadius.circular(20.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.local_fire_department,
            size: 14.sp,
            color: Fw69Colors.alertCriticalText,
          ),
          SizedBox(width: 4.w),
          Text(
            'Fire incident',
            style: TextStyle(
              fontSize: 12.sp,
              fontWeight: FontWeight.w600,
              color: Fw69Colors.alertCriticalText,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportCloseButton extends StatelessWidget {
  const _ReportCloseButton({required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Fw69Colors.neutralSurface,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onPressed,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 40.w,
          height: 40.w,
          child: Icon(Icons.close, size: 22.sp, color: Fw69Colors.neutralText),
        ),
      ),
    );
  }
}

class _ReportLocationMapCard extends StatelessWidget {
  const _ReportLocationMapCard({required this.point, required this.focus});

  final IncidentPoint? point;
  final IncidentPoint? focus;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12.r),
      child: SizedBox(
        height: 200.h,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ManilaMap(
              interactive: false,
              focus: focus,
              incidentMarkers: [
                if (point case final selected?)
                  (
                    point: selected,
                    severity: 'high',
                    active: false,
                    responder: false,
                  ),
              ],
            ),
            Positioned(
              left: 12.w,
              top: 12.h,
              child: Text(
                'INCIDENT LOCATION',
                style: TextStyle(
                  fontSize: 10.sp,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.8,
                  color: Fw69Colors.neutralTextMuted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReportCameraInfoBox extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: Fw69Colors.neutralBg,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: Fw69Colors.neutralBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.videocam_outlined, size: 22.sp, color: Fw69Colors.primary),
          SizedBox(width: 12.w),
          Expanded(
            child: Text.rich(
              TextSpan(
                style: TextStyle(
                  fontSize: 13.sp,
                  color: Fw69Colors.neutralTextMuted,
                  height: 1.45,
                ),
                children: const [
                  TextSpan(text: 'Your camera opens after you confirm. '),
                  TextSpan(
                    text: 'Responders are alerted immediately',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Fw69Colors.neutralText,
                    ),
                  ),
                  TextSpan(text: ' — they can head out while you film.'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportReporterCard extends StatelessWidget {
  const _ReportReporterCard({required this.profile});

  final ResidentProfile profile;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Fw69Colors.neutralBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12.r),
        side: const BorderSide(color: Fw69Colors.neutralBorder),
      ),
      child: Padding(
        padding: EdgeInsets.all(14.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Reporting as',
              style: TextStyle(
                fontSize: 12.sp,
                color: Fw69Colors.neutralTextMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(height: 6.h),
            Text(
              profile.fullName,
              style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w700),
            ),
            SizedBox(height: 2.h),
            Text(
              profile.phone,
              style: TextStyle(
                fontSize: 13.sp,
                color: Fw69Colors.neutralTextMuted,
              ),
            ),
            SizedBox(height: 2.h),
            Text(
              profile.email,
              style: TextStyle(
                fontSize: 13.sp,
                color: Fw69Colors.neutralTextMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReportProgressSegments extends StatelessWidget {
  const _ReportProgressSegments({required this.currentIndex});

  final int currentIndex;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(7, (i) {
        final active = i <= currentIndex;
        return Expanded(
          child: Container(
            height: 4.h,
            margin: EdgeInsets.only(right: i < 6 ? 4.w : 0),
            decoration: BoxDecoration(
              color: active
                  ? Fw69Colors.primary
                  : Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(2.r),
            ),
          ),
        );
      }),
    );
  }
}

class _ReportSentRow extends StatelessWidget {
  const _ReportSentRow({required this.label, this.value, this.valueWidget})
    : assert(value != null || valueWidget != null);

  final String label;
  final String? value;
  final Widget? valueWidget;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13.sp,
                color: Fw69Colors.neutralTextMuted,
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Align(
              alignment: Alignment.centerRight,
              child:
                  valueWidget ??
                  Text(
                    value!,
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      fontSize: 13.sp,
                      fontWeight: FontWeight.w600,
                      height: 1.35,
                    ),
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

String _reportConfirmStamp(DateTime dt) {
  const weekdays = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
  final minute = dt.minute.toString().padLeft(2, '0');
  final period = dt.hour >= 12 ? 'PM' : 'AM';
  return '${weekdays[dt.weekday % 7]}, ${months[dt.month - 1]} ${dt.day}, ${dt.year} · $hour:$minute $period';
}
