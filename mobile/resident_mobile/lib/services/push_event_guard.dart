import 'dart:collection';

/// Bounded per-session duplicate suppression for foreground notifications.
/// Android uses the same stable event tag for OS delivery in the background.
class PushEventGuard {
  final _seen = LinkedHashSet<String>();
  static final _objectId = RegExp(r'^[0-9a-fA-F]{24}$');

  static String? incidentId(Object? value) =>
      value is String && _objectId.hasMatch(value) ? value : null;

  static String eventId(Object? notificationId, String? messageId) {
    if (notificationId is String && _objectId.hasMatch(notificationId)) {
      return notificationId;
    }
    if (messageId != null && messageId.isNotEmpty) return messageId;
    return 'unknown-event';
  }

  bool accept(String id) {
    if (!_seen.add(id)) return false;
    if (_seen.length > 256) _seen.remove(_seen.first);
    return true;
  }

  void clear() => _seen.clear();
}
