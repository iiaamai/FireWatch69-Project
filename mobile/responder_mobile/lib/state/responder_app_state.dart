import 'dart:async';
import 'dart:math' as math;

import 'package:firewatch_ui/response_route.dart';
import 'package:flutter/material.dart';

import '../config/app_config.dart';
import '../services/responder_tracking_realtime.dart';
import '../services/tracking_fix_policy.dart';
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
    MapboxDirectionsService? directions,
    ResponderTrackingApiService? trackingApi,
    DateTime Function()? navigationClock,
  }) : auth = auth ?? MockAuthService(),
       _authApi = authApi ?? AuthApiService(),
       _assignmentApi = assignmentApi ?? AssignmentApiService(),
       _incidentApi = incidentApi ?? ResponderIncidentApiService(),
       _notificationApi = notificationApi ?? NotificationApiService(),
       _teamApi = teamApi ?? TeamApiService(),
       _trackingApi = trackingApi ?? ResponderTrackingApiService(),
       _navigationClock = navigationClock ?? DateTime.now,
       _directions = directions ?? MapboxDirectionsService() {
    _authApi.bindSessionGuard(SessionGuard.shared);
    _trackingApi.onAccepted = _acceptOwnRouteProgress;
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
  final MapboxDirectionsService _directions;
  final DateTime Function() _navigationClock;
  final ResponderLocationService _routeLocation = ResponderLocationService();
  final PushNotificationsService _push = PushNotificationsService(
    platform: 'responder_android',
  );

  void _startPush() => unawaited(
    _push.start(
      onOpen: (id) => unawaited(_openPushIncident(id)),
      onMessage: () => unawaited(refreshLiveData()),
      onPermission: (granted) { pushPermissionDenied = !granted; notifyListeners(); },
    ),
  );

  Future<void> _openPushIncident(String? id) async {
    if (!signedIn) return;
    final generation = _sessionGeneration;
    await refreshLiveData();
    if (!signedIn || generation != _sessionGeneration || id == null) return;
    if (incidents.any((incident) => incident.id == id)) {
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
  IncidentPoint? navigationPosition;
  String? navigationRouteError;
  bool navigationRouteLoading = false;
  bool navigationFindingLocation = false;
  bool get navigationDrivingReady =>
      navigationOpen && signedIn && _trackingForeground && navigationPosition != null;
  Timer? _routeTimer;
  bool _routeBusy = false;
  int _routeEpoch = 0;
  bool _initialFixExhausted = false;
  Completer<void>? _routeAbort;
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
  StreamSubscription<CapturedResponderFix>? _fixSubscription;
  final _streamLocation = ResponderLocationService();
  final _trackingRealtime = ResponderTrackingRealtime();
  bool get trackingConnected => _trackingRealtime.connected;
  int _trackingTick = 0;
  CapturedResponderFix? _latestFix;
  CapturedResponderFix? _pendingUpload;
  final _acknowledgedFixes = <String, CapturedResponderFix>{};
  final _requiredRouteFixes = <String, DateTime>{};
  final _socketChangesDuringSnapshot = <Object?>{};
  Timer? _uploadRetry;
  int _uploadFailures = 0;
  int _fixStreamEpoch = 0;
  int _rejectedFixes = 0;
  bool _moving = false;
  CapturedResponderFix? _motionAnchor;
  double? navigationTravelBearing;
  Map? _navigationProgress;
  String? _navigationRouteId;
  CapturedResponderFix? _navigationRouteOriginFix;
  String? navigationShareError;
  Timer? _routePublicationRetry;
  int _publicationGeneration = 0;
  int _rerouteFailures = 0;
  String? departureError;
  String? _departingAssignment;
  final _assignmentStatuses = <String, String>{};
  int _liveDataRevision = 0;

  double? get remainingNavigationMeters =>
      (_navigationProgress?['remainingDistanceMeters'] as num?)?.toDouble() ?? navigationRoute?.distanceMeters;
  double? get remainingNavigationSeconds =>
      (_navigationProgress?['remainingDurationSeconds'] as num?)?.toDouble() ?? navigationRoute?.durationSeconds;
  List<IncidentPoint> get navigationRemainingLine =>
      remainingResponseLine(navigationRoute?.coordinates ?? const [], _navigationProgress);
  bool hasDeparted(String incidentId) =>
      const {'en_route', 'on_scene'}.contains(_assignmentStatuses[incidentId]);
  int _offRouteFixes = 0;
  IncidentPoint? _offRouteStart;
  bool _trackingForeground = true;
  bool _trackingBusy = false;
  Completer<void>? _trackingDrain;

  String? _userId;
  String? get currentUserId => _userId;
  String? liveError;
  bool liveLoading = false;

  /// Layer B profile permission toggles (not OS permission_handler).
  bool permissionGps = true;
  bool permissionLiveLocation = true;
  bool permissionPush = true;
  bool pushPermissionDenied = false;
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
      _startPush();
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
    _startPush();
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
    _cancelRouteWork();
    navigationRoute = null;
    navigationOrigin = null;
    navigationDestination = null;
    navigationPosition = null;
    navigationOpen = false;
    signedIn = false;
    _departingAssignment = null;
    _assignmentStatuses.clear();
    _stopFixStream();
    _trackingRealtime.stop();
    if (!useMock) await _push.stop();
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
    final revision = ++_liveDataRevision;
    bool current() => generation == _sessionGeneration && revision == _liveDataRevision && signedIn;
    liveLoading = true;
    liveError = null;
    notifyListeners();
    try {
      final assignmentRows = await _assignmentApi.fetchAssignments();
      if (!current()) return;
      final assignmentIds = <String, String>{};
      final assignmentStatuses = <String, String>{};
      final responseRequests = <String, Reinforcement>{};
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
          assignmentIds[incidentId] = assignmentId;
          if (row['status'] is String) assignmentStatuses[incidentId] = row['status'] as String;
          final req = reinforcementFromAssignment(row);
          if (req != null) {
            responseRequests[incidentId] = req;
          }
          final incidentJson = await _incidentApi.fetchIncident(incidentId);
          if (!current()) return;
          List<Map<String, dynamic>> eventRows = [];
          try {
            eventRows = await _incidentApi.fetchEvents(incidentId);
          } catch (_) {
            eventRows = [];
          }
          if (!current()) return;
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
      final previousAssignment = _assignmentIdByIncident[openIncidentId];
      _assignmentIdByIncident
        ..clear()
        ..addAll(assignmentIds);
      _assignmentStatuses
        ..clear()
        ..addAll(assignmentStatuses);
      reinforcements
        ..clear()
        ..addAll(responseRequests);
      incidents = loaded;
      if (navigationOpen &&
          !useMock &&
          (previousAssignment != assignmentIds[openIncidentId] || !loaded.any(
            (incident) =>
                incident.id == openIncidentId &&
                !incident.status.isComplete &&
                _assignmentIdByIncident.containsKey(incident.id),
          ))) {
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

      await _refreshPushInbox();
      if (!current()) return;
      final assignmentFeed = buildFeedFromAssignments(loaded);
      final notificationFeed = notifications.map(feedFromNotification).toList();
      feed = mergeFeedEvents(assignmentFeed, notificationFeed);
    } on ApiException catch (e) {
      if (current())
        liveError = userFacingMessage(error: e);
    } catch (e) {
      if (current())
        liveError = userFacingMessage(error: e);
    } finally {
      if (current()) {
        liveLoading = false;
        notifyListeners();
      }
    }
  }

  void setTrackingForeground(bool foreground) {
    final foregroundChanged = _trackingForeground != foreground;
    _trackingForeground = foreground;
    if (foreground && signedIn && !useMock) {
      unawaited(_refreshPushPermission());
      unawaited(_refreshPushInbox());
    }
    if (!foreground) {
      _cancelRouteWork();
      navigationPosition = null;
      if (navigationOpen) notifyListeners();
      _trackingTimer?.cancel();
      _trackingTimer = null;
      _stopFixStream();
      _trackingRealtime.stop();
    } else {
      if (navigationOpen && !useMock && foregroundChanged) {
        _initialFixExhausted = false;
        _startRouteTimer();
        unawaited(refreshNavigationRoute(force: true));
        notifyListeners();
      }
      _syncTracking();
    }
  }

  Future<void> _refreshPushInbox() async {
    if (useMock || !signedIn) return;
    final generation = _sessionGeneration;
    try {
      final rows = await _notificationApi.fetchNotifications();
      if (generation != _sessionGeneration || !signedIn) return;
      final codeByIncident = {for (final i in incidents) i.id: i.incidentCode};
      final addrByIncident = {for (final i in incidents) i.id: i.addressText};
      notifications = rows.map((row) => mapApiToNotification(
        row,
        incidentCodeFallback: codeByIncident[row['relatedIncident']] ?? '',
        locationFallback: addrByIncident[row['relatedIncident']] ?? '',
      )).toList();
      feed = mergeFeedEvents(
        buildFeedFromAssignments(incidents),
        notifications.map(feedFromNotification).toList(),
      );
      notifyListeners();
    } catch (_) {
      // Keep the last successful inbox while offline.
    }
  }

  Future<void> _refreshPushPermission() async {
    final granted = await _push.notificationPermissionGranted();
    if (!signedIn) return;
    if (granted != null) { pushPermissionDenied = !granted; notifyListeners(); }
    _startPush();
  }

  void _syncTracking() {
    if (useMock ||
        !signedIn ||
        !_trackingForeground) {
      _syncFixStream();
      _trackingApi.cancelWrites();
      _trackingTimer?.cancel();
      _trackingTimer = null;
      _trackingRealtime.stop();
      if (!permissionLiveLocation || !permissionGps) trackingLocations = [];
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
    if (!permissionGps || !permissionLiveLocation) {
      _trackingApi.cancelWrites();
      trackingLocations = [];
    }
    _syncFixStream();
    if (_assignmentIdByIncidentTracked.isEmpty) {
      _trackingTimer?.cancel();
      _trackingTimer = null;
      trackingLocations = [];
      _trackingRealtime.stop();
      return;
    }
    if (_trackingTimer == null) {
      unawaited(_refreshTrackingLocations());
      _connectTracking();
      _trackingTimer = Timer.periodic(
        const Duration(seconds: 5),
        (_) {
          _trackingTick++;
          if (!_trackingRealtime.connected) {
            _connectTracking();
            unawaited(_refreshTrackingLocations());
            if (_trackingTick % 6 == 0 && !liveLoading) unawaited(refreshLiveData());
          } else if (_trackingTick % 6 == 0) {
            unawaited(_refreshTrackingLocations());
          }
        },
      );
    }
  }

  void _connectTracking() {
    unawaited(_trackingRealtime.connect(
      readToken: _authApi.readToken,
      onConnected: () {
        unawaited(_refreshTrackingLocations());
        if (!liveLoading) unawaited(refreshLiveData());
      },
      onDeparture: (_) => unawaited(refreshLiveData()),
      onUpdate: (row) {
        if (!_canPublishFix() ||
            _assignmentIdByIncidentTracked[row['incidentId']] != row['assignmentId']) return;
        final rows = {for (final item in trackingLocations) item['trackingId']: item};
        if (_trackingReadBusy) _socketChangesDuringSnapshot.add(row['trackingId']);
        final known = rows[row['trackingId']];
        final merged = known == null ? row : mergeResponseRow(known, row);
        rows[row['trackingId']] = merged;
        _acceptOwnRouteProgress(merged);
        trackingLocations = rows.values.toList();
        notifyListeners();
      },
    ));
  }

  void _stopFixStream() {
    _trackingApi.cancelWrites();
    unawaited(_streamLocation.cancelCurrent());
    final subscription = _fixSubscription;
    _fixSubscription = null;
    if (subscription != null) unawaited(subscription.cancel());
    _latestFix = null;
    _pendingUpload = null;
    _acknowledgedFixes.clear();
    _requiredRouteFixes.clear();
    _uploadRetry?.cancel();
    _uploadRetry = null;
    _uploadFailures = 0;
    _fixStreamEpoch++;
    _motionAnchor = null;
    _moving = false;
    _offRouteFixes = 0;
    _offRouteStart = null;
  }

  void _syncFixStream() {
    final eligible = !useMock && signedIn && _trackingForeground && permissionGps &&
        (navigationOpen || (permissionLiveLocation && _assignmentIdByIncidentTracked.isNotEmpty));
    if (!eligible) {
      _stopFixStream();
      return;
    }
    if (_fixSubscription != null) return;
    _fixSubscription = _streamLocation.fixes().listen(_onFix, onError: (Object _) {});
    unawaited(_requestTrackingPermissionIfNeeded());
  }

  Future<void> _requestTrackingPermissionIfNeeded() async {
    if (navigationOpen) return;
    final subscription = _fixSubscription;
    if (!await _streamLocation.permissionDenied() || subscription == null ||
        subscription != _fixSubscription) return;
    // The existing native permission request also starts the stream on grant.
    if (!navigationOpen) await _streamLocation.current();
  }

  bool _canPublishFix() => signedIn && _trackingForeground && permissionGps && permissionLiveLocation;

  int _fixAge(CapturedResponderFix fix) => _streamLocation.ageMs(fix.capturedAt) ??
      _routeLocation.ageMs(fix.capturedAt) ??
      _navigationClock().difference(fix.capturedAt).inMilliseconds;

  int _fixInterval(CapturedResponderFix sample, CapturedResponderFix previous) {
    final first = _streamLocation.motion(sample.capturedAt);
    final second = _streamLocation.motion(previous.capturedAt);
    return first != null && second != null ? first.order - second.order :
        sample.capturedAt.difference(previous.capturedAt).inMilliseconds;
  }

  bool _uploadDue(CapturedResponderFix sample, String assignment) {
    final last = _acknowledgedFixes[assignment];
    final requiredFix = _requiredRouteFixes[assignment];
    if (requiredFix != null && !sample.capturedAt.isBefore(requiredFix) &&
        (last == null || last.capturedAt.isBefore(requiredFix))) return true;
    return trackingUploadDue(sample, last, moving: _moving,
        elapsedMs: last == null ? null : _fixInterval(sample, last));
  }

  void _onFix(CapturedResponderFix sample) {
    if (!signedIn || !_trackingForeground || _fixSubscription == null) return;
    final previous = _latestFix;
    if (!acceptsTrackingFix(sample, previous, DateTime.now(), ageMs: _fixAge(sample),
        elapsedMs: previous == null ? null : _fixInterval(sample, previous))) {
      _rejectedFixes++;
      if (const bool.fromEnvironment('FIREWATCH_TRACKING_STATS')) {
        debugPrint('Tracking: rejected fix #$_rejectedFixes (age=${_fixAge(sample)}ms)');
      }
      return;
    }
    _updateTravelMotion(sample);
    _latestFix = sample;
    if (_canPublishFix() && _assignmentIdByIncidentTracked.isNotEmpty) {
      if (_assignmentIdByIncidentTracked.values.any((id) => _uploadDue(sample, id))) {
        _pendingUpload = sample;
        unawaited(_uploadFixes());
      }
    }
    if (!navigationOpen || navigationDestination == null) return;
    navigationPosition = sample.fix.point;
    final line = navigationRoute?.coordinates ?? const <IncidentPoint>[];
    final deviation = distanceFromRouteMeters(sample.fix.point, line);
    final accurate = sample.fix.accuracyMeters <= 35;
    final course = navigationTravelBearing;
    final currentRoute = navigationRoute;
    if (!_canPublishFix() && accurate && _moving && currentRoute != null) {
      final progress = privateRouteProgress(
        route: line, fix: sample.fix.point, accuracy: sample.fix.accuracyMeters, course: course,
        prior: (_navigationProgress?['meters'] as num?)?.toDouble() ?? 0,
        distance: currentRoute.distanceMeters, duration: currentRoute.durationSeconds,
      );
      if (progress != null) _navigationProgress = progress;
    }
    final reversing = _moving && accurate && course != null &&
        confidentlyReversing(sample.fix.point, line, course, sample.fix.accuracyMeters);
    final confidentlyOffRoute = line.isNotEmpty && accurate && (deviation >= 80 || reversing);
    if (confidentlyOffRoute) {
      _offRouteStart ??= sample.fix.point;
      _offRouteFixes++;
    } else if (!accurate || deviation < 55) {
      _offRouteStart = null;
      _offRouteFixes = 0;
    }
    final movingOffRoute = _offRouteFixes >= 2 &&
        distanceMeters(sample.fix.point, _offRouteStart!) >= 8;
    notifyListeners();
    if (line.isEmpty || (confidentlyOffRoute && movingOffRoute)) {
      unawaited(refreshNavigationRoute(streamFix: sample));
    }
  }

  void _updateTravelMotion(CapturedResponderFix sample) {
    final metadata = _streamLocation.motion(sample.capturedAt);
    final speed = metadata?.speed;
    if (speed != null) _moving = speed >= 0.45;
    double? course = speed != null && speed >= 0.8 ? metadata?.course : null;
    final anchor = _motionAnchor ??= sample;
    final age = _fixInterval(sample, anchor);
    final distance = distanceMeters(anchor.fix.point, sample.fix.point);
    final uncertainty = math.max(anchor.fix.accuracyMeters, sample.fix.accuracyMeters);
    if (age >= 1000 && age <= 6500 && uncertainty <= 35 &&
        distance >= math.max(3, uncertainty * 0.45)) {
      if (speed == null) _moving = distance / (age / 1000) >= 0.45;
      if (_moving) course ??= courseBetween(anchor.fix.point, sample.fix.point);
      _motionAnchor = sample;
    } else if (age > 6500 || speed != null && speed < 0.4) {
      _motionAnchor = sample;
      _moving = speed != null && speed >= 0.45;
    }
    if (course != null && sample.fix.accuracyMeters <= 35) {
      navigationTravelBearing = smoothCourse(navigationTravelBearing, course);
    }
  }

  void _acceptOwnRouteProgress(Map<String, dynamic> row) {
    if (!navigationOpen || row['responderId'] != currentUserId ||
        row['assignmentId'] != _assignmentIdByIncident[openIncidentId]) return;
    final route = row['route'] ?? row['routeProgress'];
    if (route is! Map || route['revision'] != _navigationRouteId) return;
    final progress = route['progress'];
    if (progress is Map && (progress['meters'] as num? ?? 0) >
        (_navigationProgress?['meters'] as num? ?? -1)) {
      _navigationProgress = progress;
      notifyListeners();
    }
  }

  Map<String, dynamic> _fixPayload(CapturedResponderFix fix) => {
    'coordinates': [fix.fix.point.longitude, fix.fix.point.latitude],
    'accuracyMeters': fix.fix.accuracyMeters,
    'capturedAt': fix.capturedAt.toIso8601String(),
    'uploadStartedAt': DateTime.now().toUtc().toIso8601String(),
    'fixId': '${fix.capturedAt.microsecondsSinceEpoch}:${_streamLocation.motion(fix.capturedAt)?.order ?? 0}',
    'ageMs': _fixAge(fix).clamp(0, 5000),
    if (_streamLocation.motion(fix.capturedAt)?.speed case final speed?) 'speedMps': speed,
    if (_streamLocation.motion(fix.capturedAt)?.course case final course?) 'courseDegrees': course,
  };

  Future<void> _uploadFixes() async {
    if (_trackingBusy || _uploadRetry?.isActive == true || !_canPublishFix()) return;
    final generation = _sessionGeneration;
    final streamEpoch = _fixStreamEpoch;
    bool current() => _canPublishFix() && generation == _sessionGeneration && streamEpoch == _fixStreamEpoch;
    _trackingBusy = true;
    final drain = Completer<void>();
    _trackingDrain = drain;
    try {
      while (current() && _pendingUpload != null) {
        final fix = _pendingUpload!;
        _pendingUpload = null;
        if (_fixAge(fix) < 0 || _fixAge(fix) > 5000) continue;
        var transientFailure = false;
        for (final entry in List<MapEntry<String, String>>.of(
          _assignmentIdByIncidentTracked.entries,
        )) {
          if (!current() ||
              _assignmentIdByIncidentTracked[entry.key] != entry.value) break;
          if (!_uploadDue(fix, entry.value)) continue;
          try {
            await _trackingApi.send(
              incidentId: entry.key,
              assignmentId: entry.value,
              fix: _fixPayload(fix),
            );
            if (current()) _acknowledgedFixes[entry.value] = fix;
          } on ApiException catch (error) {
            if (const {403, 409}.contains(error.statusCode) &&
                _assignmentIdByIncidentTracked[entry.key] == entry.value) {
              unawaited(_refreshTrackingLocations());
            }
            final code = error.statusCode ?? 0;
            transientFailure |= code == 0 || code == 429 || code >= 500;
          }
        }
        if (transientFailure && current()) {
          _pendingUpload ??= fix;
          final delay = 800 * (1 << _uploadFailures.clamp(0, 2).toInt());
          _uploadFailures++;
          _uploadRetry = Timer(Duration(milliseconds: delay), () {
            _uploadRetry = null;
            if (current()) unawaited(_uploadFixes());
          });
          break;
        }
        _uploadFailures = 0;
        if (_assignmentIdByIncidentTracked.isEmpty) {
          _trackingTimer?.cancel();
          _trackingTimer = null;
          trackingLocations = [];
        }
      }
    } finally {
      _trackingBusy = false;
      _trackingDrain = null;
      drain.complete();
      if (_pendingUpload != null && _canPublishFix() && _uploadRetry?.isActive != true) unawaited(_uploadFixes());
    }
  }

  bool _trackingReadBusy = false;

  Future<void> _refreshTrackingLocations() async {
    if (_trackingReadBusy || !_canPublishFix()) return;
    final generation = _sessionGeneration;
    _trackingReadBusy = true;
    _socketChangesDuringSnapshot.clear();
    try {
    if (generation != _sessionGeneration || !signedIn || !_trackingForeground)
      return;
    final locations = <Map<String, dynamic>>[];
    for (final incidentId in _assignmentIdByIncidentTracked.keys.toList()) {
      try {
        locations.addAll(await _trackingApi.fetchIncident(incidentId));
      } on ApiException catch (error) {
        if (generation != _sessionGeneration || !_canPublishFix()) return;
        if (const {401, 403, 404, 409}.contains(error.statusCode)) {
          _assignmentIdByIncidentTracked.remove(incidentId);
          if (navigationOpen && detailIncident?.id == incidentId) endNavigation();
          _syncFixStream();
        } else {
          locations.addAll(trackingLocations.where((row) => row['incidentId'] == incidentId));
        }
      }
    }
    if (generation == _sessionGeneration && _canPublishFix()) {
      final newest = {for (final row in trackingLocations) row['trackingId']: row};
      final initialKeys = locations.map((row) => row['trackingId']).toSet();
      locations.addAll([
        for (final key in _socketChangesDuringSnapshot)
          if (!initialKeys.contains(key))
            if (newest[key] case final row?) row,
      ]);
      trackingLocations = locations.where((row) =>
          _assignmentIdByIncidentTracked[row['incidentId']] == row['assignmentId']).map((row) {
        final recent = newest[row['trackingId']];
        final merged = recent == null ? row : mergeResponseRow(recent, row);
        _acceptOwnRouteProgress(merged);
        return merged;
      }).toList();
      notifyListeners();
    }
    } finally {
      _trackingReadBusy = false;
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
        permissionPush = true;
      case 'camera':
        permissionCamera = value;
      case 'status_updates':
        permissionStatusUpdates = value;
    }
    if (id == 'gps' || id == 'live_location') _syncTracking();
    if (id == 'gps' && navigationOpen) {
      if (value) {
        _startRouteTimer();
        unawaited(refreshNavigationRoute(force: true));
      } else {
        _cancelRouteWork();
        navigationPosition = null;
        navigationRouteError = 'Location is off in FireWatch. Enable Location / GPS in your profile.';
      }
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
    _stopFixStream();
    _trackingRealtime.stop();
    _cancelRouteWork();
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
    if (navigationOpen) endNavigation();
    openIncidentId = null;
    notifyListeners();
  }

  Future<void> startNavigation(String id) async {
    await _openNavigation(id, explicit: true);
    if (!useMock && navigationOpen && openIncidentId == id) {
      unawaited(confirmDeparture(id));
    }
  }

  Future<void> previewNavigation(String id) => _openNavigation(id);

  Future<void> resumeNavigation(String id) => _openNavigation(id);

  Future<void> confirmDeparture(String id) async {
    final assignment = _assignmentIdByIncident[id];
    if (!signedIn || assignment == null || hasDeparted(id) ||
        _departingAssignment == assignment) return;
    _departingAssignment = assignment;
    final generation = _sessionGeneration;
    bool current() => generation == _sessionGeneration && signedIn &&
        _assignmentIdByIncident[id] == assignment;
    departureError = null;
    notifyListeners();
    try {
      final response = await _assignmentApi.depart(assignment);
      if (!current()) return;
      final accepted = response['assignment'];
      if (accepted is Map && accepted['status'] is String) {
        _assignmentStatuses[id] = accepted['status'] as String;
      }
      final route = navigationRoute;
      final origin = _navigationRouteOriginFix;
      if (navigationOpen && openIncidentId == id && hasDeparted(id) &&
          _canPublishFix() && route != null && origin != null && _navigationRouteId == null) {
        if (_fixAge(origin) <= 15000) {
          _shareNavigationRoute(route, origin, id, assignment);
        } else {
          unawaited(refreshNavigationRoute(force: true));
        }
      }
      await refreshLiveData();
    } on ApiException catch (error) {
      if (current()) departureError = 'Departure was not confirmed. ${error.message}';
    } finally {
      if (generation == _sessionGeneration && _departingAssignment == assignment) {
        _departingAssignment = null;
        notifyListeners();
      }
    }
  }

  Future<void> _openNavigation(String id, {bool explicit = false}) async {
    if (!useMock &&
        (!signedIn ||
            !incidents.any(
              (incident) =>
                  incident.id == id &&
                  !incident.status.isComplete &&
                  _assignmentIdByIncident.containsKey(id),
            )))
      return;
    if (useMock && explicit)
      await setIncidentStatus(
        id,
        IncidentStatus.responding,
        'Team started navigation',
      );
    if (navigationOpen && openIncidentId == id) return;
    navigationOpen = true;
    openIncidentId = id;
    navigationPhase = NavigationMockPhase.following;
    navigationArrivalDismissed = false;
    _navigationStartedAt = DateTime.now();
    if (useMock) {
      _startNavigationMock();
    } else {
      _cancelRouteWork();
      navigationRoute = null;
      navigationOrigin = null;
      navigationDestination = null;
      navigationPosition = null;
      navigationRouteError = null;
      departureError = null;
      navigationTravelBearing = null;
      _navigationProgress = null;
      _navigationRouteId = null;
      _navigationRouteOriginFix = null;
      _rerouteFailures = 0;
      _lastRouteRequest = null;
      _initialFixExhausted = false;
      _syncFixStream();
      _startRouteTimer();
      unawaited(refreshNavigationRoute(force: true));
    }
    notifyListeners();
  }

  void _startRouteTimer() {
    if (!_trackingForeground) return;
    _routeTimer ??= Timer.periodic(
      const Duration(seconds: 20),
      (_) {
        final sample = _latestFix;
        if (sample != null && navigationRoute == null) {
          unawaited(refreshNavigationRoute(streamFix: sample));
        }
      },
    );
  }

  void _cancelRouteWork() {
    _publicationGeneration++;
    _routePublicationRetry?.cancel();
    _routePublicationRetry = null;
    _requiredRouteFixes.clear();
    navigationShareError = null;
    _offRouteFixes = 0;
    _offRouteStart = null;
    _routeEpoch++;
    _routeTimer?.cancel();
    _routeTimer = null;
    _routeAbort?.complete();
    _routeAbort = null;
    _trackingApi.cancelWrites();
    unawaited(_routeLocation.cancelCurrent());
    _routeBusy = false;
    navigationRouteLoading = false;
    navigationFindingLocation = false;
  }

  void endNavigation() {
    _stopNavigationMock();
    _cancelRouteWork();
    navigationRoute = null;
    _navigationProgress = null;
    _navigationRouteId = null;
    _navigationRouteOriginFix = null;
    navigationOrigin = null;
    navigationDestination = null;
    navigationPosition = null;
    navigationRouteError = null;
    navigationOpen = false;
    _syncFixStream();
    navigationArrivalDismissed = false;
    navigationPhase = NavigationMockPhase.following;
    notifyListeners();
  }

  Future<void> refreshNavigationRoute({bool force = false, CapturedResponderFix? streamFix}) async {
    if (useMock ||
        !navigationOpen ||
        !_trackingForeground ||
        !signedIn ||
        _routeBusy ||
        (_initialFixExhausted && !force && streamFix == null)) {
      return;
    }
    if (!permissionGps) {
      navigationRouteError = 'Location is off in FireWatch. Enable Location / GPS in your profile.';
      notifyListeners();
      return;
    }
    final incident = detailIncident;
    final assignmentId = incident == null ? null : _assignmentIdByIncident[incident.id];
    if (incident == null || incident.status.isComplete || assignmentId == null) {
      endNavigation();
      return;
    }
    bool fresh(CapturedResponderFix sample) {
      final age = _fixAge(sample);
      return age >= 0 && age <= 5000;
    }
    final autoDelay = Duration(seconds: 15 * (1 << _rerouteFailures.clamp(0, 3).toInt()));
    if (streamFix != null && (!fresh(streamFix) ||
        (_lastRouteRequest != null &&
         _navigationClock().difference(_lastRouteRequest!) < autoDelay))) {
      return;
    }

    final epoch = _routeEpoch;
    final generation = _sessionGeneration;
    bool isActive() =>
        epoch == _routeEpoch &&
        generation == _sessionGeneration &&
        navigationOpen &&
        signedIn &&
        _trackingForeground &&
        _assignmentIdByIncident[incident.id] == assignmentId &&
        detailIncident?.status.isComplete == false &&
        detailIncident?.id == incident.id;

    _routeBusy = true;
    final firstFix = navigationPosition == null;
    if (force) _initialFixExhausted = false;
    navigationFindingLocation = firstFix;
    if (firstFix || force) {
      navigationRouteLoading = true;
      navigationRouteError = null;
      notifyListeners();
    }

    // Start GPS immediately, in parallel with verifying the assignment.
    // Directions are requested only after the confirmed destination is known.
    final cached = streamFix ?? _latestFix;
    DateTime? fixCapturedAt = cached != null && fresh(cached) ? cached.capturedAt : null;
    final pendingFix = fixCapturedAt != null
        ? Future<ResponderFix?>.value(cached!.fix)
        : (firstFix
        ? _routeLocation.acquireForNavigation(isActive: isActive)
        : _routeLocation.acquireForNavigation(isActive: isActive, maxAttempts: 1))
        .then((fix) {
      if (fix != null) fixCapturedAt = _routeLocation.lastCapturedAt;
      if (isActive() && firstFix && fix == null) {
        navigationFindingLocation = false;
        navigationRouteError = _routeLocation.lastFailure ??
            'Current location unavailable. Check GPS and retry.';
        _initialFixExhausted = true;
        notifyListeners();
      }
      return fix;
    });
    final abort = Completer<void>();
    _routeAbort = abort;
    try {
      final assignments = await _assignmentApi.fetchAssignments();
      if (!isActive()) return;
      if (!assignments.any(
        (row) => row['id'] == assignmentId &&
            row['incidentId'] == incident.id &&
            const {'assigned', 'accepted', 'en_route', 'on_scene'}.contains(row['status']),
      )) {
        endNavigation();
        return;
      }
      final latestIncident = await _incidentApi.fetchIncident(incident.id);
      if (!isActive()) return;
      if (const [
        'resolved',
        'closed',
        'rejected',
      ].contains(latestIncident['status'])) {
        endNavigation();
        return;
      }
      final confirmedDestination = incidentPointFromLocation(latestIncident['location']);
      if (confirmedDestination == null) {
        navigationRouteError = 'The incident has no confirmed location. A route cannot be calculated.';
        _initialFixExhausted = true;
        return;
      }
      navigationDestination = confirmedDestination;

      var fix = await pendingFix;
      if (!isActive()) return;
      final newest = _latestFix;
      if (newest != null && fresh(newest) &&
          (fixCapturedAt == null || newest.capturedAt.isAfter(fixCapturedAt!))) {
        fix = newest.fix;
        fixCapturedAt = newest.capturedAt;
      }
      if (fixCapturedAt != null && fix != null) {
        final age = _fixAge((fix: fix, capturedAt: fixCapturedAt!));
        if (age < 0 || age > 5000) fix = null;
      }
      navigationFindingLocation = false;
      if (fix == null) {
        navigationRouteError = _routeLocation.lastFailure ??
            'Current location unavailable. Check GPS and retry.';
        if (firstFix) _initialFixExhausted = true;
        return;
      }
      navigationPosition = fix.point;
      navigationRouteError = null;
      notifyListeners();
      final elapsed = _navigationClock().difference(
        _lastRouteRequest ?? DateTime.fromMillisecondsSinceEpoch(0),
      );
      if (!shouldRefreshRoute(
        fix: fix.point,
        previousOrigin: navigationOrigin,
        route: navigationRoute?.coordinates ?? const [],
        elapsed: elapsed,
        manual: force,
        confirmedDeviation: streamFix != null && _offRouteFixes >= 2,
      )) {
        return;
      }
      _lastRouteRequest = _navigationClock();
      navigationRouteLoading = true;
      notifyListeners();
      final route = await _directions.route(
        origin: fix.point,
        destination: confirmedDestination,
        abortTrigger: abort.future,
      );
      if (!isActive()) return;
      navigationRoute = route;
      navigationOrigin = fix.point;
      navigationRouteError = null;
      _navigationProgress = null;
      _rerouteFailures = 0;
      _offRouteFixes = 0;
      _offRouteStart = null;
      final origin = fixCapturedAt == null ? null : (fix: fix, capturedAt: fixCapturedAt!);
      _navigationRouteOriginFix = origin;
      if (_canPublishFix() && hasDeparted(incident.id) && origin != null) {
        _shareNavigationRoute(route, origin, incident.id, assignmentId);
      } else {
        _navigationRouteId = null;
        navigationShareError = null;
      }
      notifyListeners();
    } on DirectionsException catch (error) {
      if (isActive()) {
        _rerouteFailures++;
        navigationRouteError = error.message;
      }
    } on ApiException catch (error) {
      if (!isActive()) return;
      if (const {401, 403, 404, 409}.contains(error.statusCode)) {
        endNavigation();
      } else {
        navigationRouteError = 'Unable to verify the active route. Check your connection and retry.';
      }
    } catch (_) {
      if (isActive()) {
        navigationRouteError = 'Route unavailable. Check your connection and retry.';
        if (firstFix) _initialFixExhausted = true;
      }
    } finally {
      // Never allow obsolete work to clear or overwrite a newer session.
      if (epoch == _routeEpoch && generation == _sessionGeneration) {
        // Stops the GPS acquisition if authorization/incident lookup failed.
        _routeEpoch++;
        unawaited(_routeLocation.cancelCurrent());
        if (!abort.isCompleted) abort.complete();
        _routeAbort = null;
        _routeBusy = false;
        navigationFindingLocation = false;
        navigationRouteLoading = false;
        notifyListeners();
      }
    }
  }

  void _shareNavigationRoute(DirectionsRoute route, CapturedResponderFix origin, String incidentId, String assignmentId) {
    final revision = ++_publicationGeneration;
    final routeId = '${origin.capturedAt.microsecondsSinceEpoch}:$revision';
    _navigationRouteId = routeId;
    _requiredRouteFixes[assignmentId] = origin.capturedAt;
    _routePublicationRetry?.cancel();
    navigationShareError = 'Route calculated. Waiting for sharing confirmation.';
    bool current() => revision == _publicationGeneration && _canPublishFix() &&
        navigationOpen && openIncidentId == incidentId &&
        _assignmentIdByIncidentTracked[incidentId] == assignmentId;

    Future<void> publish(int attempt) async {
      if (!current()) return;
      try {
        final accepted = _acknowledgedFixes[assignmentId];
        if (accepted == null || accepted.capturedAt.isBefore(origin.capturedAt)) {
          final candidate = _latestFix ?? origin;
          _pendingUpload = candidate;
          await _uploadFixes();
          await _trackingDrain?.future;
          if (!current()) return;
          final latest = _acknowledgedFixes[assignmentId];
          if (latest == null || latest.capturedAt.isBefore(origin.capturedAt)) {
            throw ApiException('Waiting for an accepted position', statusCode: 0);
          }
        }
        await _trackingApi.publishRoute(
          incidentId: incidentId, assignmentId: assignmentId,
          coordinates: route.coordinates.map((point) => [point.longitude, point.latitude]).toList(),
          distanceMeters: route.distanceMeters, durationSeconds: route.durationSeconds,
          originCapturedAt: origin.capturedAt, routeId: routeId,
        );
        if (!current()) return;
        navigationShareError = null;
        _requiredRouteFixes.remove(assignmentId);
        if (const bool.fromEnvironment('FIREWATCH_TRACKING_STATS')) debugPrint('Tracking: route publication acknowledged');
      } on ApiException catch (error) {
        if (!current()) return;
        final code = error.statusCode ?? 0;
        final retry = attempt < 4 && _fixAge(origin) < 26000 &&
            (code == 0 || code == 429 || code >= 500);
        navigationShareError = retry
            ? 'Route is available on this phone. Retrying sharing…'
            : 'Route is available on this phone. Sharing could not be confirmed.';
        if (retry) {
          _routePublicationRetry = Timer(Duration(seconds: 1 << attempt), () => unawaited(publish(attempt + 1)));
        } else {
          _requiredRouteFixes.remove(assignmentId);
        }
      }
      if (current()) notifyListeners();
    }
    unawaited(publish(0));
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
