import 'package:flutter_test/flutter_test.dart';

import '../lib/services/push_event_guard.dart';

void main() {
  const event = 'aaaaaaaaaaaaaaaaaaaaaaaa';
  const other = 'bbbbbbbbbbbbbbbbbbbbbbbb';

  test(
    'one foreground display per persisted event, independent of FCM message ID',
    () {
      final guard = PushEventGuard();
      expect(guard.accept(PushEventGuard.eventId(event, 'message-a')), isTrue);
      expect(guard.accept(PushEventGuard.eventId(event, 'message-b')), isFalse);
      expect(guard.accept(PushEventGuard.eventId(other, 'message-a')), isTrue);
      guard.clear();
      expect(guard.accept(event), isTrue);
    },
  );

  test('fallback identifiers and incident tap IDs are validated', () {
    expect(
      PushEventGuard.eventId(null, 'synthetic-message'),
      'synthetic-message',
    );
    expect(PushEventGuard.incidentId(other), other);
    expect(PushEventGuard.incidentId(null), isNull);
    expect(PushEventGuard.incidentId(7), isNull);
    expect(PushEventGuard.incidentId('https://evil.test/incident'), isNull);
    expect(PushEventGuard.incidentId('../unrelated'), isNull);
  });
}
