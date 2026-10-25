import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';

import '../data/seed_data.dart';
import '../models/models.dart';
import '../services/mock_auth_service.dart';

class ResidentAppState extends ChangeNotifier {
  ResidentAppState({MockAuthService? auth}) : auth = auth ?? MockAuthService();

  final MockAuthService auth;

  AppRole? role;
  final List<AppRoute> _stack = [const AppRoute.login()];
  Incident? myIncident;
  ResidentProfile profile = residentProfileSeed;
  String? bannerText;
  String? bannerIncidentId;
  DateTime alertsLastRefreshed = DateTime.now();

  /// Profile “Camera & microphone” — when false, SOS skips the live video step.
  bool sosCameraEnabled = true;

  AppRoute get screen => _stack.last;

  bool get isGuest => role == AppRole.guest;
  bool get isVerified => role == AppRole.verified;

  List<Incident> get activeNearby =>
      nearbyIncidents.where((i) => i.status.isActive).toList();

  List<Incident> get myReports {
    final live = myIncident;
    if (live == null) return pastReports;
    return [live, ...pastReports];
  }

  void navigate(AppRoute route) {
    _stack.add(route);
    notifyListeners();
  }

  void back() {
    if (_stack.length > 1) {
      _stack.removeLast();
      notifyListeners();
    }
  }

  void goTab(AppRoute route) {
    _stack
      ..clear()
      ..add(route);
    notifyListeners();
  }

  Future<void> signInVerified(String email, String password) async {
    await auth.loginResident(email, password);
    role = AppRole.verified;
    profile = residentProfileSeed.copyWithEmail(email.trim().toLowerCase());
    _stack
      ..clear()
      ..add(const AppRoute.home());
    notifyListeners();
  }

  Future<void> signInGuest() async {
    await auth.continueAsGuest();
    role = AppRole.guest;
    _stack
      ..clear()
      ..add(const AppRoute.home());
    notifyListeners();
  }

  void signOut() {
    auth.signOut();
    role = null;
    myIncident = null;
    bannerText = null;
    _stack
      ..clear()
      ..add(const AppRoute.login());
    notifyListeners();
  }

  Future<bool> updateSosCameraEnabled(bool enabled) async {
    if (!enabled) {
      sosCameraEnabled = false;
      notifyListeners();
      return true;
    }
    final camera = await Permission.camera.request();
    if (!camera.isGranted) {
      sosCameraEnabled = false;
      notifyListeners();
      return false;
    }
    await Permission.microphone.request();
    sosCameraEnabled = true;
    notifyListeners();
    return true;
  }

  void markMyReportHasVideo() {
    final mine = myIncident;
    if (mine == null) return;
    myIncident = mine.copyWith(hasVideo: true);
    notifyListeners();
  }

  void startReport(ReportDraft draft) {
    final now = DateTime.now();
    myIncident = Incident(
      id: 'local-sos',
      incidentCode: 'FW69-2026-0146',
      addressText: draft.location,
      area: 'Barangay 69, Tondo, Manila',
      severity: Severity.high,
      status: IncidentStatus.submitted,
      reportedAtLabel: _formatReportClock(now),
      reportedDateLabel: _formatReportCalendar(now),
      reportedAgo: 'Just now',
      lastUpdateLabel: _formatReportClock(now),
      distanceKm: 0,
      description: (draft.notes != null && draft.notes!.trim().isNotEmpty)
          ? draft.notes!.trim()
          : 'Resident SOS fire report (mock). Video and live tracking are placeholders until Layer D.',
      isMine: true,
      hasVideo: false,
      updates: const [
        IncidentUpdate(
          status: IncidentStatus.submitted,
          timeLabel: 'Just now',
          message: 'Your fire report has been received.',
        ),
      ],
    );
    bannerText = 'Report submitted';
    bannerIncidentId = myIncident!.id;
    notifyListeners();
  }

  String _formatReportClock(DateTime dt) {
    final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final minute = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$minute $period';
  }

  String _formatReportCalendar(DateTime dt) {
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${weekdays[dt.weekday - 1]}, ${months[dt.month - 1]} ${dt.day}, ${dt.year}';
  }

  void dismissBanner() {
    bannerText = null;
    bannerIncidentId = null;
    notifyListeners();
  }

  void refreshAlertsFeed() {
    alertsLastRefreshed = DateTime.now();
    notifyListeners();
  }

  int get activeFiresWithin1Km =>
      activeNearby.where((i) => i.distanceKm <= 1.0).length;

  void updateProfile(ResidentProfile next) {
    profile = next;
    notifyListeners();
  }

  Incident? getIncident(String id) {
    if (myIncident?.id == id) return myIncident;
    for (final i in nearbyIncidents) {
      if (i.id == id) return i;
    }
    for (final i in pastReports) {
      if (i.id == id) return i;
    }
    return null;
  }
}

extension on ResidentProfile {
  ResidentProfile copyWithEmail(String email) {
    return ResidentProfile(
      firstName: firstName,
      fullName: fullName,
      email: email,
      phone: phone,
      address: address,
      verifiedSince: verifiedSince,
    );
  }
}

class ResidentScope extends InheritedNotifier<ResidentAppState> {
  const ResidentScope({
    super.key,
    required ResidentAppState state,
    required super.child,
  }) : super(notifier: state);

  static ResidentAppState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<ResidentScope>();
    assert(scope != null, 'ResidentScope not found');
    return scope!.notifier!;
  }
}
