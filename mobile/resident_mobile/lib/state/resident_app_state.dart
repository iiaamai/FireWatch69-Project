import 'dart:async';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_config.dart';
import '../data/seed_data.dart';
import '../models/models.dart';
import '../models/incident_point.dart';
import '../services/auth_api_service.dart';
import '../services/evacuation_api_service.dart';
import '../services/http_client.dart';
import '../services/incident_api_service.dart';
import '../services/mock_auth_service.dart';
import '../services/session_guard.dart';
import '../services/push_notifications_service.dart';
import '../services/owned_incident_realtime.dart';
import '../services/sos_location.dart';
import '../utils/incident_api_map.dart';
import '../utils/user_facing_error.dart';

typedef SosSubmissionResult = ({
  Incident? receipt,
  String? error,
  bool unconfirmed,
});

class ResidentAppState extends ChangeNotifier {
  ResidentAppState({
    MockAuthService? auth,
    AuthApiService? authApi,
    IncidentApiService? incidentApi,
    EvacuationApiService? evacuationApi,
    OwnedIncidentRealtime? ownedRealtime,
    HttpClient? nearbyHttp,
    Duration ownedReportPollInterval = const Duration(seconds: 10),
  }) : auth = auth ?? MockAuthService(),
       _authApi = authApi ?? AuthApiService(),
       _incidentApi = incidentApi ?? IncidentApiService(),
       _evacuationApi = evacuationApi ?? EvacuationApiService(),
       _ownedRealtime = ownedRealtime ?? OwnedIncidentRealtime(),
       _nearbyHttp = nearbyHttp ?? HttpClient(),
       _ownedReportPollInterval = ownedReportPollInterval {
    _authApi.bindSessionGuard(SessionGuard.shared);
    if (useMock) {
      _loadMockCatalog();
    }
  }

  void Function()? onSessionExpired;

  final MockAuthService auth;
  final AuthApiService _authApi;
  final IncidentApiService _incidentApi;
  final EvacuationApiService _evacuationApi;
  final PushNotificationsService _push = PushNotificationsService(
    platform: 'resident_android',
  );
  bool pushPermissionDenied = false;
  bool nearbyAlertsEnabled = false;
  bool _foreground = true;
  bool _nearbyBusy = false;
  Timer? _nearbyTimer;
  final HttpClient _nearbyHttp;

  Future<void> _loadNearbyPreference() async {
    try {
      nearbyAlertsEnabled = (await SharedPreferences.getInstance()).getBool('firewatch_nearby_alerts_enabled') ?? false;
    } catch (_) { nearbyAlertsEnabled = false; }
    _syncNearbyAlerts();
  }

  Future<void> setNearbyAlertsEnabled(bool enabled) async {
    nearbyAlertsEnabled = enabled;
    notifyListeners();
    try { await (await SharedPreferences.getInstance()).setBool('firewatch_nearby_alerts_enabled', enabled); } catch (_) {}
    _syncNearbyAlerts();
  }

  void setAppForeground(bool foreground) {
    _foreground = foreground;
    if (foreground && isVerified && !useMock) {
      unawaited(_refreshPushPermission());
      unawaited(_refreshPushInbox());
    }
    _syncNearbyAlerts();
    if (foreground) {
      _startOwnedReportSync();
    } else {
      _stopOwnedReportSync();
      final tracked = trackingIncidentId;
      if (tracked != null) stopOwnedIncidentTracking(tracked);
    }
  }

  Future<void> _refreshPushInbox() async {
    if (useMock || !isVerified) return;
    final generation = _sessionGeneration;
    try {
      final response = await _nearbyHttp.getJson(
        '/notifications', query: {'page': '1', 'limit': '50'},
      );
      if (generation != _sessionGeneration || !isVerified) return;
      _inboxNotifications = (response['data']['notifications'] as List<dynamic>? ?? [])
          .whereType<Map>().map((row) => Map<String, dynamic>.from(row)).toList();
      notifyListeners();
    } catch (_) {
      // Keep the last successful inbox while offline.
    }
  }

  Future<void> _refreshPushPermission() async {
    final granted = await _push.notificationPermissionGranted();
    if (!isVerified) return;
    if (granted != null) { pushPermissionDenied = !granted; notifyListeners(); }
    _startPush();
  }

  void _syncNearbyAlerts() {
    _nearbyTimer?.cancel();
    _nearbyTimer = null;
    if (useMock || !isVerified || !nearbyAlertsEnabled || !_foreground) {
      if (!useMock && _userId != null) unawaited(_clearNearbyPresence());
      return;
    }
    unawaited(_publishNearbyPresence());
    _nearbyTimer = Timer.periodic(const Duration(seconds: 20), (_) => unawaited(_publishNearbyPresence()));
  }

  Future<void> _clearNearbyPresence() async {
    try { await _nearbyHttp.postJson('/notifications/nearby-presence', body: {'enabled': false}); } catch (_) {}
  }

  Future<void> _publishNearbyPresence() async {
    if (_nearbyBusy || !isVerified || !_foreground || !nearbyAlertsEnabled || screen.name == AppRouteName.report) return;
    _nearbyBusy = true;
    final userId = _userId;
    try {
      final fix = await currentSosLocation();
      if (userId != _userId || !_foreground || !nearbyAlertsEnabled) return;
      if (fix == null || fix.accuracyMeters > 100) {
        await _clearNearbyPresence();
        return;
      }
      await _nearbyHttp.postJson('/notifications/nearby-presence', body: {
        'enabled': true, 'longitude': fix.point.longitude, 'latitude': fix.point.latitude,
        'accuracyMeters': fix.accuracyMeters,
      });
      if (userId != _userId || !_foreground || !nearbyAlertsEnabled) await _clearNearbyPresence();
    } catch (_) { await _clearNearbyPresence(); }
    finally { _nearbyBusy = false; }
  }

  void _startPush() => unawaited(
    _push.start(
      onOpen: (id) => unawaited(_openPushIncident(id)),
      onMessage: () => unawaited(refreshLiveData()),
      onPermission: (granted) { pushPermissionDenied = !granted; notifyListeners(); },
    ),
  );

  Future<void> _openPushIncident(String? id) async {
    if (!isVerified) return;
    final generation = _sessionGeneration;
    await refreshLiveData();
    if (!isVerified || generation != _sessionGeneration || id == null) return;
    if (myReports.any((report) => report.id == id)) {
      navigate(AppRoute.detail(id));
    } else if (isVerified && _notifiedMapIncidents.any((incident) => incident.id == id)) {
      goTab(AppRoute.map(focusId: id));
    }
  }

  bool get useMock => AppConfig.useMock;
  bool restoringSession = !AppConfig.useMock;
  bool startupUnavailable = false;
  int _sessionGeneration = 0;
  final OwnedIncidentRealtime _ownedRealtime;
  final Duration _ownedReportPollInterval;
  Timer? _ownedReportTimer;
  Future<void>? _ownedReportRequest;
  bool _ownedRefreshPending = false;
  int _ownedWriteRevision = 0;
  int _ownedSyncTick = 0;

  void _startOwnedReportSync() {
    if (useMock || !isVerified || !_foreground || _userId == null) return;
    if (_ownedReportTimer != null) return;
    _ownedRealtime.onTracking = _receiveTracking;
    final session = _sessionGeneration;
    bool current() => session == _sessionGeneration && isVerified && _foreground;
    void connect() {
      unawaited(_ownedRealtime.ensureConnected(
        readToken: _authApi.readToken,
        onChanged: () {
          if (!current()) return;
          unawaited(_refreshOwnedReports(queueIfBusy: true));
          final incident = trackingIncidentId;
          if (incident != null) unawaited(refreshOwnedIncidentTracking(incident));
        },
      ));
    }
    _ownedSyncTick = 0;
    connect();
    unawaited(_refreshOwnedReports());
    _ownedReportTimer = Timer.periodic(_ownedReportPollInterval, (_) {
      if (!current()) return;
      _ownedSyncTick++;
      if (!_ownedRealtime.connected) {
        connect();
        unawaited(_refreshOwnedReports());
      } else if (_ownedSyncTick % 3 == 0) {
        unawaited(_refreshOwnedReports());
      }
    });
  }

  bool get trackingConnected => _ownedRealtime.connected;
  final _trackingSocketChanges = <String>{};

  String? _trackingKey(Map<String, dynamic> row) {
    final key = row['trackingId'];
    return key is String ? key : null;
  }

  void _receiveTracking(Map<String, dynamic> event) {
    if (event['kind'] == 'invalidate') {
      final incident = trackingIncidentId;
      if (incident != null && event['incidentId'] == incident && _foreground) {
        if (_trackingRequestInFlight) {
          _trackingRefreshQueued = true;
        } else {
          unawaited(refreshOwnedIncidentTracking(incident));
        }
      }
      return;
    }
    final raw = event['row'];
    if (raw is! Map || !_foreground || trackingIncidentId == null ||
        raw['incidentId'] != trackingIncidentId ||
        _trackingDeniedId == trackingIncidentId ||
        !canTrackOwnedIncident(trackingIncidentId!)) return;
    final row = Map<String, dynamic>.from(raw);
    final key = _trackingKey(row);
    if (key == null) return;
    if (_trackingRequestInFlight) _trackingSocketChanges.add(key);
    final rows = [...trackingResponderLocations];
    final index = rows.indexWhere((item) => _trackingKey(item) == key);
    if (index < 0) {
      rows.add(row);
    } else {
      rows[index] = _mergeTrackingRow(rows[index], row);
    }
    trackingResponderLocations = rows;
    trackingError = null;
    notifyListeners();
  }

  Map<String, dynamic> _mergeTrackingRow(Map<String, dynamic> current, Map<String, dynamic> incoming) {
    int time(Object? value) => DateTime.tryParse(value?.toString() ?? '')?.millisecondsSinceEpoch ?? 0;
    final merged = time(incoming['capturedAt']) >= time(current['capturedAt'])
        ? {...current, ...incoming} : {...current};
    final previousRoute = current['route'];
    final nextRoute = incoming['route'];
    if (nextRoute is Map && (previousRoute is! Map ||
        time(nextRoute['updatedAt']) >= time(previousRoute['updatedAt']))) {
      merged['route'] = nextRoute;
    } else if (previousRoute is Map) {
      merged['route'] = previousRoute;
    }
    return merged;
  }

  void _stopOwnedReportSync() {
    _ownedReportTimer?.cancel();
    _ownedReportTimer = null;
    _ownedRealtime.stop();
    _ownedRefreshPending = false;
    _ownedReportRequest = null;
    _ownedWriteRevision++;
  }

  Future<void> _refreshOwnedReports({bool queueIfBusy = false}) async {
    final userId = _userId;
    if (useMock || !isVerified || userId == null) return;
    final active = _ownedReportRequest;
    if (active != null) {
      if (queueIfBusy) _ownedRefreshPending = true;
      await active;
      return;
    }
    final session = _sessionGeneration;
    final revision = _ownedWriteRevision;
    final work = () async {
      try {
        final reports = await _incidentApi.fetchMyIncidents(userId);
        if (session != _sessionGeneration || _userId != userId || !isVerified || !_foreground) return;
        if (revision != _ownedWriteRevision) {
          _ownedRefreshPending = true;
          return;
        }
        _pastReports = reports.where((report) => report.isMine).toList();
        final activeMine = _pastReports.where((report) => report.status.isActive);
        myIncident = activeMine.firstOrNull;
        final tracked = trackingIncidentId;
        if (tracked != null && !canTrackOwnedIncident(tracked)) {
          stopOwnedIncidentTracking(tracked);
        }
        notifyListeners();
      } catch (_) {
        // A transient failure must not replace a confirmed report with stale data.
      }
    }();
    _ownedReportRequest = work;
    await work;
    if (!identical(_ownedReportRequest, work)) return;
    _ownedReportRequest = null;
    if (_ownedRefreshPending && session == _sessionGeneration && isVerified && _foreground) {
      _ownedRefreshPending = false;
      unawaited(_refreshOwnedReports());
    }
  }

  AppRole? role;
  final List<AppRoute> _stack = [const AppRoute.login()];
  Incident? myIncident;
  String? _guestLiveCredential;
  ResidentProfile profile = residentProfileSeed;
  String? bannerText;
  String? bannerIncidentId;
  Timer? _bannerTimer;
  DateTime alertsLastRefreshed = DateTime.now();
  String? trackingIncidentId;
  List<Map<String, dynamic>> trackingResponderLocations = [];
  String? trackingError;
  String? _trackingDeniedId;
  int _trackingGeneration = 0;
  bool _trackingRequestInFlight = false;
  bool _trackingRefreshQueued = false;
  String? _userId;
  String? liveError;
  bool liveLoading = false;
  bool _sosSending = false;
  static const _sosTimeout = Duration(seconds: 15);

  List<Incident> _nearbyCatalog = [];
  List<Incident> _notifiedMapIncidents = [];
  List<Map<String, dynamic>> _inboxNotifications = [];
  List<Map<String, dynamic>> get inboxNotifications => _inboxNotifications;

  Future<void> openNotification(Map<String, dynamic> notification) async {
    if (!isVerified) return;
    final id = notification['id'];
    if (id is String) {
      try { await _nearbyHttp.patchJson('/notifications/$id/read', body: {}); } catch (_) {}
    }
    final incidentId = notification['relatedIncident'];
    if (incidentId is String) {
      await _openPushIncident(incidentId);
    } else {
      await refreshLiveData();
    }
  }
  String? _mapAlertRecipient;

  List<Incident> get mapIncidents {
    if (!isVerified && !isGuest) return const [];
    final authenticated = isVerified && _userId != null;
    final submitted = myIncident;
    return selectResidentMapIncidents(
      ownReports: authenticated ? myReports : [?submitted],
      recipientAlerts: authenticated && _mapAlertRecipient == _userId
          ? _notifiedMapIncidents
          : const [],
    );
  }

  List<IncidentPoint> get incidentMapPoints =>
      mapIncidents.map((i) => i.mapPoint).nonNulls.toList(growable: false);
  List<Incident> _pastReports = [];
  List<FeedItem> _recentUpdates = [];
  List<EvacCenter> _evacCenters = [];

  bool sosCameraEnabled = true;

  AppRoute get screen => _stack.last;

  bool get isGuest => role == AppRole.guest;
  bool get isVerified => role == AppRole.verified;

  List<EvacCenter> get evacCenters => _evacCenters;
  List<FeedItem> get recentUpdates => _recentUpdates;

  List<Incident> get activeNearby =>
      _nearbyCatalog.where((i) => i.status.isActive).toList();

  List<Incident> get myReports {
    final live = myIncident;
    if (live == null) return _pastReports;
    if (_pastReports.any((p) => p.id == live.id)) {
      return _pastReports.map((p) => p.id == live.id ? live : p).toList();
    }
    return [live, ..._pastReports];
  }

  void _loadMockCatalog() {
    _nearbyCatalog = List.of(nearbyIncidents);
    _pastReports = List.of(pastReports);
    _recentUpdates = List.of(recentUpdates);
    _evacCenters = List.of(evacCenters);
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
      if (user['role'] != 'registered_resident') {
        await _authApi.signOut();
        return;
      }
      _userId = user['id'] as String?;
      profile = profileFromApiUser(user);
      role = AppRole.verified;
      _stack
        ..clear()
        ..add(const AppRoute.home());
      notifyListeners();
      _startPush();
      _startOwnedReportSync();
      await _loadNearbyPreference();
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

  Future<void> signInVerified(String email, String password) async {
    liveError = null;
    if (useMock) {
      await auth.loginResident(email, password);
      role = AppRole.verified;
      profile = residentProfileSeed.copyWithEmail(email.trim().toLowerCase());
    } else {
      await _authApi.login(email, password);
      final user = await _authApi.fetchMe();
      _userId = user['id'] as String?;
      profile = profileFromApiUser(user);
      role = AppRole.verified;
      _startPush();
      _startOwnedReportSync();
      await _loadNearbyPreference();
      await refreshLiveData();
    }
    _stack
      ..clear()
      ..add(const AppRoute.home());
    notifyListeners();
  }

  Future<void> registerResident({
    required String fullName,
    required String email,
    required String password,
    String? phoneNumber,
    String? homeAddress,
  }) async {
    liveError = null;
    if (useMock) {
      return;
    }
    await _authApi.register(
      accountType: 'registered_resident',
      fullName: fullName,
      email: email,
      password: password,
      phoneNumber: phoneNumber,
      homeAddress: homeAddress,
    );
    await _authApi.signOut();
  }

  Future<void> signInGuest() async {
    _sessionGeneration++;
    _stopOwnedReportSync();
    _ownedReportRequest = null;
    liveError = null;
    if (!useMock) await _push.stop();
    if (useMock) {
      await auth.continueAsGuest();
    } else {
      await _authApi.signOut();
      _userId = null;
      await _refreshPublicCatalog(authenticated: false);
    }
    role = AppRole.guest;
    _stack
      ..clear()
      ..add(const AppRoute.home());
    notifyListeners();
  }

  Future<void> signOut() async {
    _sessionGeneration++;
    _stopOwnedReportSync();
    _ownedReportRequest = null;
    _nearbyTimer?.cancel();
    await _clearNearbyPresence();
    if (!useMock) await _push.stop();
    role = null;
    liveLoading = false;
    restoringSession = false;
    startupUnavailable = false;
    if (useMock) {
      auth.signOut();
    } else {
      await _authApi.signOut();
    }
    role = null;
    _userId = null;
    trackingIncidentId = null;
    _trackingDeniedId = null;
    trackingResponderLocations = [];
    trackingError = null;
    _trackingGeneration++;
    _trackingRequestInFlight = false;
    _mapAlertRecipient = null;
    _notifiedMapIncidents = [];
    _inboxNotifications = [];
    myIncident = null;
    _guestLiveCredential = null;
    _bannerTimer?.cancel();
    bannerText = null;
    bannerIncidentId = null;
    if (!useMock) {
      _nearbyCatalog = [];
      _pastReports = [];
      _recentUpdates = [];
      _evacCenters = [];
    } else {
      _loadMockCatalog();
    }
    _stack
      ..clear()
      ..add(const AppRoute.login());
    notifyListeners();
  }

  Future<void> refreshLiveData() async {
    if (useMock) return;
    final generation = _sessionGeneration;
    liveLoading = true;
    liveError = null;
    notifyListeners();
    try {
      if (isVerified && _userId != null) {
        await _refreshPushInbox();
        await _refreshPublicCatalog(authenticated: true);
        if (generation != _sessionGeneration ||
            !isVerified ||
            _userId == null) {
          return;
        }
        await _refreshOwnedReports(queueIfBusy: true);
        if (generation != _sessionGeneration || !isVerified) return;
        await _refreshMapAlerts();
        if (generation != _sessionGeneration) return;
        try {
          final centers = await _evacuationApi.fetchCenters();
          if (generation == _sessionGeneration) _evacCenters = centers;
        } catch (_) {
          if (generation == _sessionGeneration) _evacCenters = [];
        }
      } else if (isGuest) {
        await _refreshPublicCatalog(authenticated: false);
      }
      alertsLastRefreshed = DateTime.now();
    } on ApiException catch (e) {
      if (generation == _sessionGeneration) {
        liveError = userFacingMessage(error: e);
      }
    } catch (e) {
      if (generation == _sessionGeneration) {
        liveError = userFacingMessage(error: e);
      }
    } finally {
      if (generation == _sessionGeneration) {
        liveLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> _refreshMapAlerts() async {
    final userId = _userId;
    _mapAlertRecipient = null;
    _notifiedMapIncidents = [];
    if (userId == null || !isVerified) return;
    try {
      final notifiedIds = await _incidentApi.fetchNotifiedIncidentIds();
      final catalog = {
        for (final incident in _nearbyCatalog) incident.id: incident,
      };
      final alerts = <Incident>[];
      for (final id in notifiedIds) {
        if (!isVerified || _userId != userId) return;
        final incident =
            catalog[id] ??
            await _incidentApi.fetchNotifiedMapIncident(id, userId: userId);
        if (incident != null && incident.status.isActive) alerts.add(incident);
      }
      if (!isVerified || _userId != userId) return;
      _notifiedMapIncidents = alerts;
      _mapAlertRecipient = userId;
    } catch (_) {
      // No confirmed recipient records means no non-owned incident pins.
    }
  }

  Future<void> _refreshPublicCatalog({required bool authenticated}) async {
    final generation = _sessionGeneration;
    final rows = authenticated && _userId != null
        ? await _incidentApi.fetchPublicIncidents(tokenUserId: _userId)
        : await _incidentApi.fetchPublicIncidentsAnonymous();
    if (generation != _sessionGeneration) return;
    _nearbyCatalog = rows;
    _recentUpdates = rows.take(5).map(feedFromIncident).toList();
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

  Future<SosSubmissionResult> startReport(ReportDraft draft) async {
    if (_sosSending) {
      return (
        receipt: null,
        error: 'An SOS report is already sending.',
        unconfirmed: false,
      );
    }
    final guest = isGuest;
    final userId = _userId;
    if (!guest && (!isVerified || (!useMock && userId == null))) {
      return (
        receipt: null,
        error: 'Sign in or continue as guest to report.',
        unconfirmed: false,
      );
    }
    _sosSending = true;
    try {
      if (useMock) {
        _startReportMock(draft);
        return (receipt: myIncident, error: null, unconfirmed: false);
      }

      final Incident created;
      String? guestCredential;
      if (guest) {
        final result = await _incidentApi
            .submitGuestReport(draft)
            .timeout(_sosTimeout);
        created = result.incident;
        guestCredential = result.liveCredential;
      } else {
        created = await _incidentApi
            .submitResidentReport(userId: userId!, draft: draft)
            .timeout(_sosTimeout);
      }

      if (created.id.trim().isEmpty || created.incidentCode.trim().isEmpty) {
        return _unconfirmedSos();
      }

      final receipt = created.copyWith(isMine: true);
      // There is no need to re-fetch alerts or video tokens to confirm receipt.
      if ((guest && isGuest) || (!guest && isVerified && _userId == userId)) {
        _guestLiveCredential = guestCredential;
        myIncident = receipt;
        if (!guest) {
          _ownedWriteRevision++;
          _pastReports = [
            receipt,
            ..._pastReports.where((i) => i.id != receipt.id),
          ];
        }
        _showBanner('Report received · #${receipt.incidentCode}', receipt.id);
      }
      return (receipt: receipt, error: null, unconfirmed: false);
    } on ApiException catch (error) {
      // Connection errors, gateway failures, and malformed acknowledgments
      // cannot prove that the server did not already save the incident.
      if (const {400, 401, 403, 422}.contains(error.statusCode)) {
        return (
          receipt: null,
          error: userFacingMessage(error: error),
          unconfirmed: false,
        );
      }
      return _unconfirmedSos();
    } catch (_) {
      return _unconfirmedSos();
    } finally {
      _sosSending = false;
    }
  }

  SosSubmissionResult _unconfirmedSos() => (
    receipt: null,
    error: 'FireWatch could not confirm delivery. The report may already have been received. Check for an existing report before sending another. If you are in immediate danger, call emergency services.',
    unconfirmed: true,
  );

  bool get canOpenSosVideo =>
      sosCameraEnabled &&
      !useMock &&
      (!isGuest || _guestLiveCredential?.trim().isNotEmpty == true);

  Future<LiveAccess> requestMyLiveToken() async {
    final incident = myIncident;
    if (incident == null || useMock) {
      throw StateError('Live video is unavailable for this report.');
    }
    if (isGuest && _guestLiveCredential == null) {
      throw StateError('Guest live video access has expired.');
    }
    return _incidentApi.requestLiveToken(
      incident.id,
      guestCredential: isGuest ? _guestLiveCredential : null,
    );
  }

  void _startReportMock(ReportDraft draft) {
    final now = DateTime.now();
    myIncident = Incident(
      id: 'local-sos',
      mapPoint: draft.mapPoint,
      incidentCode: 'FW69-2026-0146',
      addressText: draft.location.trim().isNotEmpty
          ? draft.location.trim()
          : '',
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
          : 'Resident SOS fire report from the mobile app.',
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
    _showBanner('Demo report (not sent)', myIncident!.id);
  }

  String _formatReportClock(DateTime dt) {
    final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final minute = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$minute $period';
  }

  String _formatReportCalendar(DateTime dt) {
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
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
    return '${weekdays[dt.weekday - 1]}, ${months[dt.month - 1]} ${dt.day}, ${dt.year}';
  }

  void dismissBanner() {
    _bannerTimer?.cancel();
    bannerText = null;
    bannerIncidentId = null;
    notifyListeners();
  }

  void _showBanner(String message, String? incidentId) {
    _bannerTimer?.cancel();
    bannerText = message;
    bannerIncidentId = incidentId;
    _bannerTimer = Timer(const Duration(seconds: 10), dismissBanner);
    notifyListeners();
  }

  @override
  void dispose() {
    _sessionGeneration++;
    _stopOwnedReportSync();
    _ownedReportRequest = null;
    _nearbyTimer?.cancel();
    _bannerTimer?.cancel();
    super.dispose();
  }

  Future<void> refreshAlertsFeed() async {
    if (useMock) {
      alertsLastRefreshed = DateTime.now();
      notifyListeners();
      return;
    }
    await refreshLiveData();
  }

  int get activeFiresWithin1Km =>
      activeNearby.where((i) => i.distanceKm <= 1.0).length;

  void updateProfile(ResidentProfile next) {
    profile = next;
    notifyListeners();
  }

  Future<String?> saveProfile({
    required String fullName,
    required String phone,
    required String address,
  }) async {
    if (isGuest) return 'Sign in with a resident account to edit your profile.';
    if (useMock) {
      updateProfile(
        ResidentProfile(
          firstName: fullName.split(' ').first,
          fullName: fullName,
          email: profile.email,
          phone: phone,
          address: address,
          verifiedSince: profile.verifiedSince,
        ),
      );
      return null;
    }
    try {
      liveError = null;
      final user = await _authApi.patchMe({
        'fullName': fullName.trim(),
        'phoneNumber': phone.trim(),
        'homeAddress': address.trim(),
      });
      profile = profileFromApiUser(user);
      notifyListeners();
      return null;
    } on ApiException catch (e) {
      return userFacingMessage(error: e);
    }
  }

  Incident? getIncident(String id) {
    if (myIncident?.id == id) return myIncident;
    // Private owned data precedes the public catalog, which can be older.
    for (final i in _pastReports) {
      if (i.id == id) return i;
    }
    for (final i in mapIncidents) {
      if (i.id == id) return i;
    }
    for (final i in _nearbyCatalog) {
      if (i.id == id) return i;
    }
    return null;
  }

  bool canTrackOwnedIncident(String incidentId) {
    final incident = myReports.where((row) => row.id == incidentId).firstOrNull;
    return isVerified && incident != null && incident.isMine &&
        incident.hasActiveResponse && incident.status.isActive;
  }

  Future<void> openOwnedIncidentTracking(String incidentId) async {
    if (!_foreground || !canTrackOwnedIncident(incidentId)) return;
    _trackingDeniedId = null;
    _trackingGeneration++;
    _trackingRequestInFlight = false;
    trackingIncidentId = incidentId;
    trackingResponderLocations = [];
    trackingError = null;
    notifyListeners();
    await refreshOwnedIncidentTracking(incidentId);
  }

  Future<void> refreshOwnedIncidentTracking(String incidentId) async {
    if (useMock ||
        !isVerified ||
        !_foreground ||
        trackingIncidentId != incidentId ||
        _trackingDeniedId == incidentId ||
        _trackingRequestInFlight)
      return;
    if (!canTrackOwnedIncident(incidentId)) {
      stopOwnedIncidentTracking(incidentId);
      return;
    }
    final generation = _sessionGeneration;
    final request = ++_trackingGeneration;
    _trackingRequestInFlight = true;
    _trackingSocketChanges.clear();
    try {
      final rows = await _incidentApi.fetchOwnedIncidentResponderLocations(
        incidentId,
      );
      if (generation != _sessionGeneration ||
          request != _trackingGeneration ||
          trackingIncidentId != incidentId ||
          !_foreground ||
          !canTrackOwnedIncident(incidentId)) {
        return;
      }
      final latest = {
        for (final row in trackingResponderLocations)
          if (_trackingKey(row) case final key?) key: row,
      };
      final snapshotKeys = rows.map(_trackingKey).toSet();
      trackingResponderLocations = [
        for (final row in rows)
          if (latest[_trackingKey(row)] case final current?)
            _mergeTrackingRow(current, row)
          else
            row,
        for (final key in _trackingSocketChanges)
          if (!snapshotKeys.contains(key))
            if (latest[key] case final row?) row,
      ];
      trackingError = null;
      notifyListeners();
    } on ApiException catch (error) {
      if (generation != _sessionGeneration ||
          request != _trackingGeneration ||
          trackingIncidentId != incidentId) {
        return;
      }
      if (error.statusCode == 404 ||
          error.statusCode == 409 ||
          error.statusCode == 403) {
        _trackingDeniedId = incidentId;
        trackingResponderLocations = [];
        trackingError = 'Responder tracking is no longer available.';
        notifyListeners();
        unawaited(_refreshOwnedReports(queueIfBusy: true));
      } else {
        trackingError = 'Responder locations are temporarily unavailable.';
        notifyListeners();
      }
    } catch (_) {
      if (generation == _sessionGeneration &&
          request == _trackingGeneration &&
          trackingIncidentId == incidentId) {
        trackingError = 'Responder locations are temporarily unavailable.';
        notifyListeners();
      }
    } finally {
      if (request == _trackingGeneration) {
        _trackingRequestInFlight = false;
        if (_trackingRefreshQueued) {
          _trackingRefreshQueued = false;
          unawaited(refreshOwnedIncidentTracking(incidentId));
        }
      }
    }
  }

  void stopOwnedIncidentTracking(String incidentId, {bool notify = true}) {
    if (trackingIncidentId != incidentId) return;
    _trackingGeneration++;
    _trackingRequestInFlight = false;
    trackingIncidentId = null;
    trackingResponderLocations = [];
    trackingError = null;
    if (notify) notifyListeners();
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
