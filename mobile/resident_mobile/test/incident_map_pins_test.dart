import 'package:flutter_test/flutter_test.dart';
import 'package:resident_mobile/utils/incident_api_map.dart';

void main() {
  test('pins only active owned reports and recipient alerts, deduplicated', () {
    Map<String, dynamic> row(
      String id,
      String owner, {
      String status = 'submitted',
    }) => {
      'id': id,
      'reportedBy': owner,
      'status': status,
      'location': {
        'type': 'Point',
        'coordinates': [120.99, 14.59],
      },
    };
    final mine = mapApiIncidentToUi(row('mine', 'me'), currentUserId: 'me');
    final unrelated = mapApiIncidentToUi(
      row('private', 'other'),
      currentUserId: 'me',
    );
    final alert = mapApiIncidentToUi(
      row('alert', 'other'),
      currentUserId: 'me',
    );
    final closed = mapApiIncidentToUi(row('closed', 'other', status: 'closed'));
    final points = selectResidentMapIncidents(
      ownReports: [mine, unrelated],
      recipientAlerts: [alert, closed, mine],
    );
    expect(points.map((i) => i.id), unorderedEquals(['mine', 'alert']));
    expect(points.firstWhere((i) => i.id == 'alert').isMine, isFalse);
    expect(mine.mapPoint, (longitude: 120.99, latitude: 14.59));
  });
}
