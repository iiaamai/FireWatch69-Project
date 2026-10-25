import 'dart:async';

import 'package:flutter/material.dart';

import '../data/seed_data.dart';
import '../models/models.dart';
import '../services/mock_auth_service.dart';

/// Layer B mock progression on the navigation screen (not real GPS).
enum NavigationMockPhase { following, offRoute, rerouted, arrived }

class ResponderAppState extends ChangeNotifier {
  ResponderAppState({MockAuthService? auth}) : auth = auth ?? MockAuthService();

  final MockAuthService auth;

  bool signedIn = false;
  AppTab tab = AppTab.incidents;
  List<AssignedIncident> incidents = List.of(seedIncidents);
  List<AppNotification> notifications = List.of(seedNotifications);
  List<FeedEvent> feed = List.of(seedFeed);
  ResponderProfile profile = responderProfileSeed;
  String? openIncidentId;
  bool navigationOpen = false;
  NavigationMockPhase navigationPhase = NavigationMockPhase.following;
  bool navigationArrivalDismissed = false;
  DateTime? _navigationStartedAt;
  Timer? _navigationMockTimer;
  final Map<String, Reinforcement> reinforcements = Map.of(seedReinforcements);

  /// Layer B profile permission toggles (not OS permission_handler).
  bool permissionGps = true;
  bool permissionLiveLocation = true;
  bool permissionPush = true;
  bool permissionCamera = false;
  bool permissionStatusUpdates = true;

  bool get showNavigationArrival =>
      navigationOpen &&
      navigationPhase == NavigationMockPhase.arrived &&
      !navigationArrivalDismissed;

  AssignedIncident? get detailIncident {
    final id = openIncidentId;
    if (id == null) return null;
    for (final i in incidents) {
      if (i.id == id) return i;
    }
    return null;
  }

  AssignedIncident? get activeAssignment {
    for (final i in incidents) {
      if (i.teamName.startsWith('Engine 1') && i.status.isEnRouteBucket) return i;
    }
    for (final i in incidents) {
      if (i.status.isEnRouteBucket) return i;
    }
    return null;
  }

  int get unreadCount => notifications.where((n) => !n.read).length;

  List<AssignedIncident> bucket(String id) {
    return incidents.where((i) {
      if (id == 'onscene') return i.status.isOnSceneBucket;
      if (id == 'completed') return i.status.isComplete;
      return i.status.isEnRouteBucket;
    }).toList();
  }

  Future<void> signIn(String email, String password) async {
    await auth.login(email, password);
    signedIn = true;
    profile = responderProfileSeed.copyWith(email: email.trim().toLowerCase());
    tab = AppTab.incidents;
    notifyListeners();
  }

  void signOut() {
    auth.signOut();
    signedIn = false;
    openIncidentId = null;
    _stopNavigationMock();
    navigationOpen = false;
    _resetProfilePermissions();
    notifyListeners();
  }

  void _resetProfilePermissions() {
    permissionGps = true;
    permissionLiveLocation = true;
    permissionPush = true;
    permissionCamera = false;
    permissionStatusUpdates = true;
  }

  void setProfilePermission(String id, bool value) {
    switch (id) {
      case 'gps':
        permissionGps = value;
      case 'live_location':
        permissionLiveLocation = value;
      case 'push':
        permissionPush = value;
      case 'camera':
        permissionCamera = value;
      case 'status_updates':
        permissionStatusUpdates = value;
    }
    notifyListeners();
  }

  bool profilePermission(String id) {
    return switch (id) {
      'gps' => permissionGps,
      'live_location' => permissionLiveLocation,
      'push' => permissionPush,
      'camera' => permissionCamera,
      'status_updates' => permissionStatusUpdates,
      _ => false,
    };
  }

  @override
  void dispose() {
    _stopNavigationMock();
    super.dispose();
  }

  void setTab(AppTab next) {
    tab = next;
    notifyListeners();
  }

  void openIncident(String id) {
    if (incidents.any((i) => i.id == id)) {
      openIncidentId = id;
      navigationOpen = false;
      notifyListeners();
    }
  }

  void closeIncident() {
    openIncidentId = null;
    notifyListeners();
  }

  void startNavigation(String id) {
    setIncidentStatus(id, IncidentStatus.responding, 'Team started navigation');
    navigationOpen = true;
    openIncidentId = id;
    navigationPhase = NavigationMockPhase.following;
    navigationArrivalDismissed = false;
    _navigationStartedAt = DateTime.now();
    _startNavigationMock();
    notifyListeners();
  }

  void endNavigation() {
    _stopNavigationMock();
    navigationOpen = false;
    navigationArrivalDismissed = false;
    navigationPhase = NavigationMockPhase.following;
    notifyListeners();
  }

  void dismissNavigationArrival() {
    navigationArrivalDismissed = true;
    notifyListeners();
  }

  void confirmNavigationOnScene(String id) {
    setIncidentStatus(id, IncidentStatus.onScene, 'On scene (geofence mock)');
    endNavigation();
  }

  void _startNavigationMock() {
    _navigationMockTimer?.cancel();
    _navigationMockTimer = Timer.periodic(const Duration(seconds: 1), (_) => _tickNavigationMock());
    _tickNavigationMock();
  }

  void _stopNavigationMock() {
    _navigationMockTimer?.cancel();
    _navigationMockTimer = null;
    _navigationStartedAt = null;
  }

  void _tickNavigationMock() {
    if (!navigationOpen || _navigationStartedAt == null) return;
    final elapsed = DateTime.now().difference(_navigationStartedAt!);
    final next = elapsed >= const Duration(seconds: 22)
        ? NavigationMockPhase.arrived
        : elapsed >= const Duration(seconds: 15)
            ? NavigationMockPhase.rerouted
            : elapsed >= const Duration(seconds: 8)
                ? NavigationMockPhase.offRoute
                : NavigationMockPhase.following;
    if (next != navigationPhase) {
      navigationPhase = next;
      notifyListeners();
    }
  }

  void setIncidentStatus(String id, IncidentStatus status, [String? detail]) {
    incidents = incidents.map((i) {
      if (i.id != id) return i;
      return i.copyWith(
        status: status,
        timeline: [
          ...i.timeline,
          TimelineEvent(
            label: status.label,
            timeLabel: _now(),
            detail: detail ?? 'Engine 1 · Alpha',
          ),
        ],
      );
    }).toList();
    feed = [
      FeedEvent(
        id: 'f-${DateTime.now().millisecondsSinceEpoch}',
        incidentId: id,
        incidentCode: incidents.firstWhere((i) => i.id == id).incidentCode,
        text: 'Status changed to ${status.label}',
        timeLabel: _now(),
        kind: FeedKind.status,
      ),
      ...feed,
    ];
    notifyListeners();
  }

  void requestReinforcement(String id, Reinforcement req) {
    reinforcements[id] = req;
    feed = [
      FeedEvent(
        id: 'f-${DateTime.now().millisecondsSinceEpoch}',
        incidentId: id,
        incidentCode: incidents.firstWhere((i) => i.id == id).incidentCode,
        text: 'Reinforcement requested: ${req.type}',
        timeLabel: _now(),
        kind: FeedKind.reinforcement,
      ),
      ...feed,
    ];
    notifyListeners();
  }

  void markRead(String id) {
    notifications = notifications.map((n) => n.id == id ? n.copyWith(read: true) : n).toList();
    notifyListeners();
  }

  void markAllRead() {
    notifications = notifications.map((n) => n.copyWith(read: true)).toList();
    notifyListeners();
  }

  void updateProfile(ResponderProfile next) {
    profile = next;
    notifyListeners();
  }

  String _now() {
    final n = DateTime.now();
    return '${n.hour.toString().padLeft(2, '0')}:${n.minute.toString().padLeft(2, '0')}';
  }
}
