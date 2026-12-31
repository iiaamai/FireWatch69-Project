import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_config.dart';
import '../data/seed_data.dart';
import '../models/models.dart';
import '../services/auth_api_service.dart';
import '../services/http_client.dart';
import '../services/mock_auth_service.dart';
import '../services/session_guard.dart';
import '../services/responder_api_service.dart';
import '../services/mapbox_directions_service.dart';
import '../services/responder_location_service.dart';
import '../services/route_refresh_policy.dart';
import '../services/push_notifications_service.dart';
import '../models/incident_point.dart';
import '../utils/responder_api_map.dart';
import '../utils/user_facing_error.dart';

/// Layer B mock progression on the navigation screen (not real GPS).
enum NavigationMockPhase { following, offRoute, rerouted, arrived }

class ResponderAppState extends ChangeNotifier {
  ResponderAppState({
    MockAuthService? auth,
    AuthApiService? authApi,
    AssignmentApiService? assignmentApi,
    ResponderIncidentApiService? incidentApi,
    NotificationApiService? notificationApi,
    TeamApiService? teamApi,
  }) : auth = auth ?? MockAuthService(),
       _authApi = authApi ?? AuthApiService(),
       _assignmentApi = assignmentApi ?? AssignmentApiService(),
       _incidentApi = incidentApi ?? ResponderIncidentApiService(),
       _notificationApi = notificationApi ?? NotificationApiService(),
       _teamApi = teamApi ?? TeamApiService(),
       _trackingApi = ResponderTrackingApiService() {
    _authApi.bindSessionGuard(SessionGuard.shared);
    if (useMock) {
      _loadMockCatalog();
    }
  }

  void Function()? onSessionExpired;

  final MockAuthService auth;
  final AuthApiService _authApi;
  final AssignmentApiService _assignmentApi;
  final ResponderIncidentApiService _incidentApi;
  final NotificationApiService _notificationApi;
  final TeamApiService _teamApi;
  final ResponderTrackingApiService _trackingApi;
  final MapboxDirectionsService _directions = MapboxDirectionsService();
  final ResponderLocationService _routeLocation = ResponderLocationService();
  final PushNotificationsService _push = PushNotificationsService(
    platform: 'responder_android',
  );

  void _startPush() => unawaited(
    _push.start(
      onOpen: (id) => unawaited(_openPushIncident(id)),
      onMessage: () => unawaited(refreshLiveData()),
    ),
  );

  Future<void> _loadPushPreference() async {
    try {
      permissionPush =
          (await SharedPreferences.getInstance()).getBool(
            'firewatch_push_notifications_enabled',
          ) ??
          true;
    } catch (_) {
      permissionPush = true;
    }
  }

  Future<void> _applyPushPreference(bool enabled) async {
    try {
      await (await SharedPreferences.getInstance()).setBool(
        'firewatch_push_notifications_enabled',
        enabled,
      );
    } catch (_) {
      // Notification preference is optional; OS permission remains authoritative.
    }
    if (useMock) return;
    if (enabled && signedIn) {
      _startPush();
    } else if (!enabled) {
      await _push.stop();
    }
  }

  Future<void> _openPushIncident(String? id) async {
    if (!signedIn || id == null) return;
    await refreshLiveData();
    if (signedIn && incidents.any((incident) => incident.id == id)) {
      openIncident(id);
    }
  }

  bool get useMock => AppConfig.useMock;
  bool restoringSession = !AppConfig.useMock;
  bool startupUnavailable = false;
  int _sessionGeneration = 0;

  List<TeamMember> _liveTeamMembers = [];

  bool signedIn = false;
  AppTab tab = AppTab.incidents;
  List<AssignedIncident> incidents = [];
  List<AppNotification> notifications = [];
  List<FeedEvent> feed = [];
  ResponderProfile profile = responderProfileSeed;
  String? openIncidentId;
  bool navigationOpen = false;
  DirectionsRoute? navigationRoute;
  IncidentPoint? navigationOrigin;
  IncidentPoint? navigationDestination;
  String? navigationRouteError;
  bool navigationRouteLoading = false;
  Timer? _routeTimer;
  bool _routeBusy = false;
  DateTime? _lastRouteRequest;
  NavigationMockPhase navigationPhase = NavigationMockPhase.following;
  bool navigationArrivalDismissed = false;
  DateTime? _navigationStartedAt;
  Timer? _navigationMockTimer;
  final Map<String, Reinforcement> reinforcements = {};
  final Map<String, String> _assignmentIdByIncident = {};
  final Map<String, String> _assignmentIdByIncidentTracked = {};
  List<Map<String, dynamic>> trackingLocations = [];
  Timer? _trackingTimer;
  bool _trackingForeground = true;
  bool _trackingBusy = false;

  String? _userId;
  String? get currentUserId => _userId;
  String? liveError;
  bool liveLoading = false;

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

  List<TeamMember> get teamMembers {
    if (useMock) return seedTeamMembers;
    return _liveTeamMembers;
  }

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

  Future<void> bootstrapSession() async {
    if (useMock) return;
    restoringSession = true;
    startupUnavailable = false;
    notifyListeners();
    final generation = ++_sessionGeneration;
    SessionGuard.shared.onSessionExpired = () => onSessionExpired?.call();
    try {
      var token = await _authApi.readToken();
      final refresh = await _authApi.readRefreshToken();
      if ((token == null || token.isEmpty) &&
          (refresh != null && refresh.isNotEmpty)) {
        await _authApi.refreshSession();
        token = await _authApi.readToken();
      }
      if (token == null || token.isEmpty) return;
      final user = await _authApi.fetchMe();
      if (generation != _sessionGeneration) return;
      if (user['role'] != 'responder') {
        await _authApi.signOut();
        return;
      }
      _userId = user['id'] as String?;
      profile = profileFromApiUser(user);
      signedIn = true;
      notifyListeners();
      await _loadPushPreference();
      if (permissionPush) _startPush();
      unawaited(refreshLiveData());
    } on ApiException catch (e) {
      if (generation != _sessionGeneration) return;
      if (e.statusCode == 401 || e.statusCode == 403) {
        await _authApi.signOut();
      } else {
        startupUnavailable = true;
      }
    } catch (_) {
      if (generation == _sessionGeneration) startupUnavailable = true;
    } finally {
      if (generation == _sessionGeneration) {
        restoringSession = false;
        notifyListeners();
      }
    }
  }

  void _loadMockCatalog() {
    incidents = List.of(seedIncidents);
    notifications = List.of(seedNotifications);
    feed = List.of(seedFeed);
    reinforcements
      ..clear()
      ..addAll(seedReinforcements);
  }

  Future<void> signIn(String email, String password) async {
    liveError = null;
    if (useMock) {
      await auth.login(email, password);
      signedIn = true;
      profile = responderProfileSeed.copyWith(
        email: email.trim().toLowerCase(),
      );
      _loadMockCatalog();
      tab = AppTab.incidents;
      notifyListeners();
      return;
    }

    await _authApi.login(email, password);
    final user = await _authApi.fetchMe();
    if (user['role'] != 'responder') {
      await _authApi.signOut();
      throw Exception('This app is for responder accounts only.');
    }
    _userId = user['id'] as String?;
    profile = profileFromApiUser(user);
    signedIn = true;
    tab = AppTab.incidents;
    await _loadPushPreference();
    if (permissionPush) _startPush();
    await refreshLiveData();
    notifyListeners();
  }

  /// Returns true when the account must wait for admin activation.
  Future<bool> registerResponder({
    required String fullName,
    required String email,
    required String password,
    String? phoneNumber,
    String? homeAddress,
    String? departmentOrTeam,
  }) async {
    if (useMock) {
      throw Exception('Registration is only available against the live API.');
    }
    final data = await _authApi.register(
      accountType: 'responder',
      fullName: fullName,
      email: email,
      password: password,
      phoneNumber: phoneNumber,
      homeAddress: homeAddress,
      departmentOrTeam: departmentOrTeam,
    );
    await _authApi.signOut();
    return data['requiresActivation'] == true;
  }

  Future<void> signOut() async {
    _sessionGeneration++;
    if (!useMock) await _push.stop();
    _routeTimer?.cancel();
    _routeTimer = null;
    navigationRoute = null;
    navigationOpen = false;
    signedIn = false;
    liveLoading = false;
    restoringSession = false;
    startupUnavailable = false;
    if (useMock) {
      auth.signOut();
    } else {
      await _authApi.signOut();
    }
    signedIn = false;
    openIncidentId = null;
    _userId = null;
    _assignmentIdByIncident.clear();
    reinforcements.clear();
    _liveTeamMembers = [];
    _trackingTimer?.cancel();
    _trackingTimer = null;
    trackingLocations = [];
    _stopNavigationMock();
    navigationOpen = false;
    _resetProfilePermissions();
    if (useMock) {
      _loadMockCatalog();
    } else {
      incidents = [];
      notifications = [];
      feed = [];
      _liveTeamMembers = [];
    }
    notifyListeners();
  }

  Future<void> refreshLiveData() async {
    if (useMock || !signedIn) return;
    final generation = _sessionGeneration;
    liveLoading = true;
    liveError = null;
    notifyListeners();
    try {
      final assignmentRows = await _assignmentApi.fetchAssignments();
      if (generation != _sessionGeneration || !signedIn) return;
      _assignmentIdByIncident.clear();
      reinforcements.clear();

      final loaded = <AssignedIncident>[];
      var loadFailed = false;

      for (final row in assignmentRows) {
        final incidentId = row['incidentId'] as String?;
        final assignmentId = row['id'] as String?;
        if (incidentId == null || assignmentId == null) {
          loadFailed = true;
          continue;
        }
        try {
          _assignmentIdByIncident[incidentId] = assignmentId;
          final req = reinforcementFromAssignment(row);
          if (req != null) {
            reinforcements[incidentId] = req;
          }
          final incidentJson = await _incidentApi.fetchIncident(incidentId);
          if (generation != _sessionGeneration || !signedIn) return;
          List<Map<String, dynamic>> eventRows = [];
          try {
            eventRows = await _incidentApi.fetchEvents(incidentId);
          } catch (_) {
            eventRows = [];
          }
          if (generation != _sessionGeneration || !signedIn) return;
          final updates = mapApiEventsToIncidentUpdates(eventRows);
          loaded.add(
            mapApiToAssignedIncident(
              incidentJson: incidentJson,
              assignmentId: assignmentId,
              updates: updates,
              assignmentJson: row,
            ),
          );
        } catch (_) {
          loadFailed = true;
        }
      }
      incidents = loaded;
      if (navigationOpen &&
          !useMock &&
          !loaded.any(
            (incident) =>
                incident.id == openIncidentId &&
                !incident.status.isComplete &&
                _assignmentIdByIncident.containsKey(incident.id),
          )) {
        endNavigation();
      }
      _syncTracking();

      if (loadFailed) {
        liveError = 'Something went wrong. Please try again.';
      }

      final teamId = _primaryTeamIdFromAssignments(assignmentRows);
      if (teamId != null) {
        await _loadTeamRoster(teamId);
      } else {
        _liveTeamMembers = [];
      }

      final notifRows = await _notificationApi.fetchNotifications();
      if (generation != _sessionGeneration || !signedIn) return;
      final codeByIncident = {for (final i in incidents) i.id: i.incidentCode};
      final addrByIncident = {for (final i in incidents) i.id: i.addressText};
      notifications = notifRows
          .map(
            (n) => mapApiToNotification(
              n,
              incidentCodeFallback: codeByIncident[n['relatedIncident']] ?? '',
              locationFallback: addrByIncident[n['relatedIncident']] ?? '',
            ),
          )
          .toList();

      final assignmentFeed = buildFeedFromAssignments(loaded);
      final notificationFeed = notifications.map(feedFromNotification).toList();
      feed = mergeFeedEvents(assignmentFeed, notificationFeed);
    } on ApiException catch (e) {
      if (generation == _sessionGeneration)
        liveError = userFacingMessage(error: e);
    } catch (e) {
      if (generation == _sessionGeneration)
        liveError = userFacingMessage(error: e);
    } finally {
      if (generation == _sessionGeneration) {
        liveLoading = false;
        notifyListeners();
      }
    }
  }

  void setTrackingForeground(bool foreground) {
    _trackingForeground = foreground;
    if (!foreground) {
      _routeTimer?.cancel();
      _routeTimer = null;
      _trackingTimer?.cancel();
      _trackingTimer = null;
    } else {
      if (navigationOpen && !useMock) {
        _routeTimer ??= Timer.periodic(
          const Duration(seconds: 20),
          (_) => unawaited(refreshNavigationRoute()),
        );
        unawaited(refreshNavigationRoute(force: true));
      }
      _syncTracking();
    }
  }

  void _syncTracking() {
    if (useMock ||
        !signedIn ||
        !_trackingForeground ||
        !permissionLiveLocation) {
      _trackingTimer?.cancel();
      _trackingTimer = null;
      if (!permissionLiveLocation) trackingLocations = [];
      return;
    }
    _assignmentIdByIncidentTracked
      ..clear()
      ..addEntries(
        incidents
            .where((incident) => !incident.status.isComplete)
            .map(
              (incident) =>
                  MapEntry(incident.id, _assignmentIdByIncident[incident.id]),
            )
            .where((entry) => entry.value != null)
            .map((entry) => MapEntry(entry.key, entry.value!)),
      );
    if (_assignmentIdByIncidentTracked.isEmpty) {
      _trackingTimer?.cancel();
      _trackingTimer = null;
      trackingLocations = [];
      return;
    }
    if (_trackingTimer == null) {
      unawaited(_updateTracking());
      _trackingTimer = Timer.periodic(
        const Duration(seconds: 10),
        (_) => unawaited(_updateTracking()),
      );
    }
  }

  Future<void> _updateTracking() async {
    if (_trackingBusy ||
        !signedIn ||
        !_trackingForeground ||
        !permissionLiveLocation)
      return;
    final generation = _sessionGeneration;
    _trackingBusy = true;
    try {
      final fix = await _trackingApi.capture();
      if (generation == _sessionGeneration &&
          signedIn &&
          _trackingForeground &&
          permissionLiveLocation) {
        for (final entry in List<MapEntry<String, String>>.of(
          _assignmentIdByIncidentTracked.entries,
        )) {
          try {
            await _trackingApi.send(
              incidentId: entry.key,
              assignmentId: entry.value,
              fix: fix,
            );
          } on ApiException catch (error) {
            if (error.statusCode == 403 || error.statusCode == 409)
              _assignmentIdByIncidentTracked.remove(entry.key);
          }
        }
        if (_assignmentIdByIncidentTracked.isEmpty) {
          _trackingTimer?.cancel();
          _trackingTimer = null;
          trackingLocations = [];
        }
      }
    } on ApiException {
      // Permission decline and transient network failures keep the app usable.
    } finally {
      _trackingBusy = false;
    }
    if (generation != _sessionGeneration || !signedIn || !_trackingForeground)
      return;
    final locations = <Map<String, dynamic>>[];
    for (final incidentId in _assignmentIdByIncidentTracked.keys) {
      try {
        locations.addAll(await _trackingApi.fetchIncident(incidentId));
      } on ApiException {
        /* keep the last visible map state */
      }
    }
    if (generation == _sessionGeneration && signedIn) {
      trackingLocations = locations;
      notifyListeners();
    }
  }

  String? _primaryTeamIdFromAssignments(List<Map<String, dynamic>> rows) {
    for (final row in rows) {
      final teamId = row['teamId'] as String?;
      if (teamId != null && teamId.isNotEmpty) return teamId;
    }
    return null;
  }

  Future<void> _loadTeamRoster(String teamId) async {
    final generation = _sessionGeneration;
    try {
      final detail = await _teamApi.fetchTeamDetail(teamId);
      if (generation != _sessionGeneration || !signedIn) return;
      final team = detail['team'] as Map<String, dynamic>?;
      if (team != null) {
        profile = profileWithTeamContext(profile, team);
      }
      _liveTeamMembers = mapTeamDetailToMembers(
        teamDetail: detail,
        currentUserId: _userId,
      );
    } on ApiException catch (e) {
      if (generation != _sessionGeneration || !signedIn) return;
      liveError ??= userFacingMessage(error: e);
      _liveTeamMembers = [];
    } catch (_) {
      if (generation != _sessionGeneration || !signedIn) return;
      liveError ??= 'Something went wrong. Please try again.';
      _liveTeamMembers = [];
    }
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
        unawaited(_applyPushPreference(value));
      case 'camera':
        permissionCamera = value;
      case 'status_updates':
        permissionStatusUpdates = value;
    }
    if (id == 'live_location') _syncTracking();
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
    _routeTimer?.cancel();
    _trackingTimer?.cancel();
    _stopNavigationMock();
    super.dispose();
  }

  void setTab(AppTab next) {
    tab = next;
    if (!useMock &&
        signedIn &&
        (next == AppTab.alerts || next == AppTab.team || next == AppTab.map)) {
      refreshLiveData();
    } else {
      notifyListeners();
    }
  }

  void openIncident(String id) {
    if (incidents.any((i) => i.id == id)) {
      if (navigationOpen) endNavigation();
      openIncidentId = id;
      notifyListeners();
    }
  }

  void closeIncident() {
    openIncidentId = null;
    notifyListeners();
  }

  Future<void> startNavigation(String id) async {
    if (!useMock &&
        (!signedIn ||
            !incidents.any(
              (incident) =>
                  incident.id == id &&
                  !incident.status.isComplete &&
                  _assignmentIdByIncident.containsKey(id),
            )))
      return;
    if (useMock)
      await setIncidentStatus(
        id,
        IncidentStatus.responding,
        'Team started navigation',
      );
    navigationOpen = true;
    openIncidentId = id;
    navigationPhase = NavigationMockPhase.following;
    navigationArrivalDismissed = false;
    _navigationStartedAt = DateTime.now();
    if (useMock) {
      _startNavigationMock();
    } else {
      navigationRoute = null;
      navigationOrigin = null;
      navigationDestination = null;
      navigationRouteError = null;
      _lastRouteRequest = null;
      _routeTimer?.cancel();
      _routeTimer = Timer.periodic(
        const Duration(seconds: 20),
        (_) => unawaited(refreshNavigationRoute()),
      );
      unawaited(refreshNavigationRoute(force: true));
    }
    notifyListeners();
  }

  void endNavigation() {
    _stopNavigationMock();
    _routeTimer?.cancel();
    _routeTimer = null;
    navigationRoute = null;
    navigationOrigin = null;
    navigationDestination = null;
    navigationRouteLoading = false;
    navigationRouteError = null;
    navigationOpen = false;
    navigationArrivalDismissed = false;
    navigationPhase = NavigationMockPhase.following;
    notifyListeners();
  }

  Future<void> refreshNavigationRoute({bool force = false}) async {
    if (useMock ||
        !navigationOpen ||
        !_trackingForeground ||
        !signedIn ||
        _routeBusy)
      return;
    final incident = detailIncident;
    final destination = incident?.currentMapPoint;
    if (incident == null ||
        incident.status.isComplete ||
        destination == null ||
        !_assignmentIdByIncident.containsKey(incident.id)) {
      navigationRouteError =
          destination == null && incident != null && !incident.status.isComplete
          ? 'The incident has no confirmed location. A route cannot be calculated.'
          : 'This incident is no longer available for navigation.';
      _routeTimer?.cancel();
      _routeTimer = null;
      notifyListeners();
      return;
    }
    _routeBusy = true;
    final generation = _sessionGeneration;
    final routeSession = _navigationStartedAt;
    try {
      final assignments = await _assignmentApi.fetchAssignments();
      if (!navigationOpen ||
          generation != _sessionGeneration ||
          routeSession != _navigationStartedAt ||
          !_trackingForeground)
        return;
      final assignmentId = _assignmentIdByIncident[incident.id];
      if (!assignments.any(
        (row) => row['id'] == assignmentId && row['incidentId'] == incident.id,
      )) {
        endNavigation();
        return;
      }
      final latestIncident = await _incidentApi.fetchIncident(incident.id);
      if (!navigationOpen ||
          generation != _sessionGeneration ||
          routeSession != _navigationStartedAt ||
          !_trackingForeground)
        return;
      if (const [
        'resolved',
        'closed',
        'rejected',
      ].contains(latestIncident['status'])) {
        endNavigation();
        return;
      }
      final confirmedDestination = incidentPointFromLocation(
        latestIncident['location'],
      );
      if (confirmedDestination == null) {
        navigationRouteError = 'The incident has no confirmed location. A route cannot be calculated.';
        notifyListeners();
        return;
      }
      navigationDestination = confirmedDestination;
      final fix = await _routeLocation.current();
      if (!navigationOpen ||
          generation != _sessionGeneration ||
          routeSession != _navigationStartedAt)
        return;
      if (fix == null) {
        final denied = await _routeLocation.permissionDenied();
        if (!navigationOpen ||
            generation != _sessionGeneration ||
            routeSession != _navigationStartedAt)
          return;
        navigationRouteError = denied
            ? 'Location permission denied. Allow location access in device settings, then retry.'
            : 'Current location unavailable. Check GPS and retry.';
        notifyListeners();
        return;
      }
      if (fix.accuracyMeters > 100) {
        navigationRouteError = 'GPS is too approximate for navigation. Move to an open area or retry.';
        notifyListeners();
        return;
      }
      final elapsed = DateTime.now().difference(
        _lastRouteRequest ?? DateTime.fromMillisecondsSinceEpoch(0),
      );
      if (!shouldRefreshRoute(
        fix: fix.point,
        previousOrigin: navigationOrigin,
        route: navigationRoute?.coordinates ?? const [],
        elapsed: elapsed,
        manual: force,
      )) {
        return;
      }
      _lastRouteRequest = DateTime.now();
      navigationRouteLoading = true;
      navigationRouteError = null;
      notifyListeners();
      if (assignmentId != null) {
        try {
          await _trackingApi.send(
            incidentId: incident.id,
            assignmentId: assignmentId,
            fix: {
              'coordinates': [fix.point.longitude, fix.point.latitude],
              'accuracyMeters': fix.accuracyMeters,
              'capturedAt': DateTime.now().toUtc().toIso8601String(),
            },
          );
        } on ApiException {
          // The route can still be shown locally when sharing is unavailable.
        }
      }
      final route = await _directions.route(
        origin: fix.point,
        destination: confirmedDestination,
      );
      if (!navigationOpen ||
          generation != _sessionGeneration ||
          routeSession != _navigationStartedAt ||
          !_trackingForeground ||
          detailIncident?.id != incident.id ||
          !_assignmentIdByIncident.containsKey(incident.id))
        return;
      navigationRoute = route;
      navigationOrigin = fix.point;
      navigationRouteError = null;
      notifyListeners();
      if (assignmentId != null) {
        try {
          await _trackingApi.publishRoute(
            incidentId: incident.id,
            assignmentId: assignmentId,
            coordinates: route.coordinates
                .map((point) => [point.longitude, point.latitude])
                .toList(),
            distanceMeters: route.distanceMeters,
            durationSeconds: route.durationSeconds,
          );
        } on ApiException {
          // The local route remains useful if sharing its estimate fails.
        }
      }
    } on DirectionsException catch (error) {
      if (navigationOpen && generation == _sessionGeneration) {
        navigationRouteError = error.message;
        notifyListeners();
      }
    } catch (_) {
      if (navigationOpen && generation == _sessionGeneration) {
        navigationRouteError =
            'Route unavailable. Check your connection and retry.';
        notifyListeners();
      }
    } finally {
      _routeBusy = false;
      navigationRouteLoading = false;
      if (navigationOpen &&
          generation == _sessionGeneration &&
          routeSession == _navigationStartedAt)
        notifyListeners();
    }
  }

  void dismissNavigationArrival() {
    navigationArrivalDismissed = true;
    notifyListeners();
  }

  Future<void> confirmNavigationOnScene(String id) async {
    await setIncidentStatus(
      id,
      IncidentStatus.onScene,
      'On scene (manual confirmation)',
    );
    endNavigation();
  }

  void _startNavigationMock() {
    _navigationMockTimer?.cancel();
    _navigationMockTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _tickNavigationMock(),
    );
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

  Future<void> setIncidentStatus(
    String id,
    IncidentStatus status, [
    String? detail,
  ]) async {
    if (useMock) {
      _applyLocalStatus(id, status, detail);
      return;
    }
    try {
      liveError = null;
      await _incidentApi.patchStatus(
        id,
        status: statusToApi(status),
        note: detail,
      );
      await _reloadIncident(id);
    } on ApiException catch (e) {
      liveError = userFacingMessage(error: e);
      notifyListeners();
      rethrow;
    }
  }

  void _applyLocalStatus(String id, IncidentStatus status, [String? detail]) {
    incidents = incidents.map((i) {
      if (i.id != id) return i;
      return i.copyWith(
        status: status,
        timeline: [
          ...i.timeline,
          TimelineEvent(
            label: status.label,
            timeLabel: _now(),
            detail: detail ?? i.teamName,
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

  Future<void> _reloadIncident(String id) async {
    final assignmentId = _assignmentIdByIncident[id];
    if (assignmentId == null) {
      await refreshLiveData();
      return;
    }
    final assignmentRows = await _assignmentApi.fetchAssignments();
    final assignment = assignmentRows
        .where((row) => row["id"] == assignmentId && row["incidentId"] == id)
        .firstOrNull;
    if (assignment == null) {
      await refreshLiveData();
      return;
    }
    final incidentJson = await _incidentApi.fetchIncident(id);
    final eventRows = await _incidentApi.fetchEvents(id);
    final updates = mapApiEventsToIncidentUpdates(eventRows);
    final mapped = mapApiToAssignedIncident(
      incidentJson: incidentJson,
      assignmentId: assignmentId,
      updates: updates,
      assignmentJson: assignment,
    );
    incidents = incidents.map((i) => i.id == id ? mapped : i).toList();
    _syncTracking();
    notifyListeners();
  }

  Future<void> requestReinforcement(
    String id,
    Reinforcement req, {
    String? notes,
  }) async {
    if (useMock) {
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
      return;
    }

    final assignmentId = _assignmentIdByIncident[id];
    if (assignmentId == null) {
      throw ApiException('No assignment found for this incident');
    }
    await _assignmentApi.requestReinforcement(
      assignmentId,
      notes: notes ?? req.reason,
    );
    reinforcements[id] = req;
    await refreshLiveData();
  }

  Future<void> markRead(String id) async {
    if (useMock) {
      notifications = notifications
          .map((n) => n.id == id ? n.copyWith(read: true) : n)
          .toList();
      notifyListeners();
      return;
    }
    await _notificationApi.markRead(id);
    notifications = notifications
        .map((n) => n.id == id ? n.copyWith(read: true) : n)
        .toList();
    notifyListeners();
  }

  Future<void> markAllRead() async {
    if (useMock) {
      notifications = notifications.map((n) => n.copyWith(read: true)).toList();
      notifyListeners();
      return;
    }
    await _notificationApi.markAllRead();
    notifications = notifications.map((n) => n.copyWith(read: true)).toList();
    notifyListeners();
  }

  void updateProfile(ResponderProfile next) {
    profile = next;
    notifyListeners();
  }

  Future<String?> saveProfileFields({
    required String fullName,
    required String phone,
  }) async {
    if (useMock) {
      profile = profile.copyWith(
        fullName: fullName.trim(),
        phone: phone.trim(),
      );
      notifyListeners();
      return null;
    }
    try {
      liveError = null;
      final user = await _authApi.patchMe({
        'fullName': fullName.trim(),
        'phoneNumber': phone.trim(),
      });
      profile = profileFromApiUser(user);
      await refreshLiveData();
      notifyListeners();
      return null;
    } on ApiException catch (e) {
      return userFacingMessage(error: e);
    }
  }

  Future<String?> changePassword(String password) async {
    if (useMock) {
      return null;
    }
    try {
      await _authApi.patchMe({'password': password});
      return null;
    } on ApiException catch (e) {
      return userFacingMessage(error: e);
    }
  }

  String _now() {
    final n = DateTime.now();
    return '${n.hour.toString().padLeft(2, '0')}:${n.minute.toString().padLeft(2, '0')}';
  }
}
