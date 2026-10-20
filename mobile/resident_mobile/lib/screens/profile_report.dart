import 'package:flutter/material.dart';

import '../fw_screen.dart';


import '../constants.dart';
import '../data/seed_data.dart';
import '../models/models.dart';
import '../state/resident_app_state.dart';
import '../widgets/fw_widgets.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _location = true;
  bool _notifications = true;
  bool _camera = true;

  @override
  Widget build(BuildContext context) {
    final app = ResidentScope.of(context);
    final p = app.profile;
    final total = app.myReports.length;
    final active = app.myReports.where((i) => i.status.isActive).length;

    return ListView(
      padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 24.h),
      children: [
        Card(
          child: Padding(
            padding: EdgeInsets.all(16.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.fullName, style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold)),
                SizedBox(height: 4.h),
                Text('Verified resident · since ${p.verifiedSince}', style: TextStyle(color: Fw69Colors.neutralTextMuted)),
                SizedBox(height: 12.h),
                Text(p.phone),
                Text(p.email),
                Text(p.address),
                SizedBox(height: 12.h),
                OutlinedButton.icon(
                  onPressed: () async {
                    final name = TextEditingController(text: p.fullName);
                    final phone = TextEditingController(text: p.phone);
                    final email = TextEditingController(text: p.email);
                    final address = TextEditingController(text: p.address);
                    final saved = await showModalBottomSheet<bool>(
                      context: context,
                      isScrollControlled: true,
                      builder: (ctx) => Padding(
                        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom, left: 16, right: 16, top: 16),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('Edit profile', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18.sp)),
                            TextField(controller: name, decoration: const InputDecoration(labelText: 'Full name')),
                            TextField(controller: phone, decoration: const InputDecoration(labelText: 'Mobile')),
                            TextField(controller: email, decoration: const InputDecoration(labelText: 'Email')),
                            TextField(controller: address, decoration: const InputDecoration(labelText: 'Address')),
                            SizedBox(height: 12.h),
                            FilledButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              child: Text('Save changes'),
                            ),
                            SizedBox(height: 16.h),
                          ],
                        ),
                      ),
                    );
                    if (saved == true && context.mounted) {
                      app.updateProfile(
                        ResidentProfile(
                          firstName: name.text.split(' ').first,
                          fullName: name.text,
                          email: email.text,
                          phone: phone.text,
                          address: address.text,
                          verifiedSince: p.verifiedSince,
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.edit_outlined),
                  label: Text('Edit profile'),
                ),
              ],
            ),
          ),
        ),
        ListTile(
          leading: const Icon(Icons.assignment_outlined),
          title: Text('My reports'),
          subtitle: Text('$total reports · $active active'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => app.goTab(const AppRoute.reports()),
        ),
        SizedBox(height: 8.h),
        Text('Manage permissions', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16.sp)),
        SwitchListTile(
          title: Text('Location (GPS)'),
          subtitle: Text('Used when you report a fire. Live tracking is Layer D.'),
          value: _location,
          onChanged: (v) => setState(() => _location = v),
        ),
        SwitchListTile(
          title: Text('Notifications'),
          subtitle: Text('In-app alerts for report status (mock).'),
          value: _notifications,
          onChanged: (v) => setState(() => _notifications = v),
        ),
        SwitchListTile(
          title: Text('Camera & microphone'),
          subtitle: Text(_camera ? 'Needed later for SOS video.' : 'SOS will send a report without live video.'),
          value: _camera,
          onChanged: (v) => setState(() => _camera = v),
        ),
        SizedBox(height: 16.h),
        OutlinedButton.icon(
          onPressed: app.signOut,
          icon: const Icon(Icons.logout),
          label: Text('Sign out'),
          style: OutlinedButton.styleFrom(
            foregroundColor: Fw69Colors.alertCriticalText,
            side: const BorderSide(color: Fw69Colors.alertCriticalBorder),
            minimumSize: Size.fromHeight(48.h),
          ),
        ),
      ],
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

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => _step = 'confirm');
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = ResidentScope.of(context);
    if (_step == 'locating') {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(),
            SizedBox(height: 16.h),
            Text('Getting your location…', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18.sp)),
            Text('Using a mock pin for responders', style: TextStyle(color: Fw69Colors.neutralTextMuted)),
            TextButton(onPressed: app.back, child: Text('Cancel')),
          ],
        ),
      );
    }
    if (_step == 'confirm') {
      return _confirm(app);
    }
    if (_step == 'video') {
      return Padding(
        padding: EdgeInsets.all(20.w),
        child: Column(
          children: [
            const ScreenHeader(title: 'SOS sent'),
            SizedBox(height: 16.h),
            const VideoPlaceholder(),
            SizedBox(height: 16.h),
            Text('#${app.myIncident?.incidentCode ?? ''}'),
            Text('Live camera is a placeholder until Layer D.'),
            const Spacer(),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Fw69Colors.neutralActive, minimumSize: Size.fromHeight(48.h)),
              onPressed: () => setState(() => _step = 'sent'),
              child: Text('Continue without video'),
            ),
          ],
        ),
      );
    }
    final mine = app.myIncident;
    return Padding(
      padding: EdgeInsets.all(20.w),
      child: Column(
        children: [
          const Icon(Icons.check_circle, color: Fw69Colors.neutralText, size: 48),
          SizedBox(height: 12.h),
          Text('Fire Incident Report Sent', style: TextStyle(fontSize: 22.sp, fontWeight: FontWeight.w800)),
          SizedBox(height: 8.h),
          Text('Responders have your mock location. Live video and GPS come later.'),
          SizedBox(height: 16.h),
          if (mine != null) ...[
            ListTile(title: Text('Incident ID'), trailing: Text('#${mine.incidentCode}')),
            ListTile(title: Text('Location'), trailing: Text(mine.addressText, textAlign: TextAlign.end)),
            ListTile(title: Text('Status'), trailing: StatusChip(status: mine.status)),
          ],
          const Spacer(),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Fw69Colors.neutralActive, minimumSize: Size.fromHeight(48.h)),
            onPressed: () {
              if (app.isGuest) {
                app.goTab(const AppRoute.myReport());
              } else if (mine != null) {
                app.goTab(const AppRoute.home());
                app.navigate(AppRoute.detail(mine.id));
              }
            },
            child: Text('View incident updates'),
          ),
          TextButton(onPressed: () => app.goTab(const AppRoute.home()), child: Text('Back to home')),
        ],
      ),
    );
  }

  Widget _confirm(ResidentAppState app) {
    final guest = app.isGuest;
    final digits = _phone.text.replaceAll(RegExp(r'\D'), '');
    final nameError = guest && _name.text.trim().length < 2 ? 'Enter your name or a display name.' : null;
    final phoneError = guest && !RegExp(r'^(09\d{9}|639\d{9})$').hasMatch(digits)
        ? 'Enter an 11-digit mobile number (09XX XXX XXXX).'
        : null;

    return Column(
      children: [
        ScreenHeader(title: 'Report Fire Incident?', onBack: app.back),
        Expanded(
          child: ListView(
            padding: EdgeInsets.all(20.w),
            children: [
              const MapPlaceholder(height: 160),
              SizedBox(height: 12.h),
              Text(defaultAddress, style: TextStyle(fontWeight: FontWeight.w600)),
              Text('Pin is mock data — map coming soon.', style: TextStyle(fontSize: 12.sp, color: Fw69Colors.neutralTextMuted)),
              SizedBox(height: 12.h),
              Text('Your camera would open after confirm. Video is a placeholder in Layer B.'),
              if (guest) ...[
                SizedBox(height: 16.h),
                Text('Your details', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16.sp)),
                TextField(controller: _name, decoration: const InputDecoration(labelText: 'Name or display name')),
                if (_touched && nameError != null) Text(nameError, style: TextStyle(color: Fw69Colors.alertCriticalText, fontSize: 12.sp)),
                TextField(controller: _phone, decoration: const InputDecoration(labelText: 'Mobile number', hintText: '09XX XXX XXXX')),
                if (_touched && phoneError != null) Text(phoneError, style: TextStyle(color: Fw69Colors.alertCriticalText, fontSize: 12.sp)),
                TextField(controller: _notes, decoration: const InputDecoration(labelText: 'Landmark or details (optional)')),
              ],
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.all(16.w),
          child: Column(
            children: [
              FilledButton.icon(
                onPressed: () {
                  setState(() => _touched = true);
                  if (nameError != null || phoneError != null) return;
                  app.startReport(
                    ReportDraft(
                      location: defaultAddress,
                      reporterName: _name.text.trim(),
                      reporterPhone: digits,
                      notes: _notes.text,
                    ),
                  );
                  setState(() => _step = 'video');
                },
                icon: const Icon(Icons.send),
                label: Text('Confirm + Send SOS'),
                style: FilledButton.styleFrom(minimumSize: Size.fromHeight(52.h)),
              ),
              TextButton(onPressed: app.back, child: Text('Cancel')),
            ],
          ),
        ),
      ],
    );
  }
}
