class SessionGuard {
  SessionGuard._();
  static final SessionGuard shared = SessionGuard._();

  Future<void> Function()? refreshSession;
  void Function()? onSessionExpired;
  Future<void>? _inFlight;

  Future<bool> tryRefresh() async {
    final refresh = refreshSession;
    if (refresh == null) {
      return false;
    }
    _inFlight ??= refresh();
    try {
      await _inFlight;
      return true;
    } catch (_) {
      return false;
    } finally {
      _inFlight = null;
    }
  }

  void notifySessionExpired() {
    onSessionExpired?.call();
  }
}