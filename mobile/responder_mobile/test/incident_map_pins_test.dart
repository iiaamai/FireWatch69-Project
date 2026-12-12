import 'package:flutter_test/flutter_test.dart';
import 'package:responder_mobile/models/incident_point.dart';
import 'package:responder_mobile/models/models.dart';
import 'package:responder_mobile/utils/responder_api_map.dart';

void main() {
  test('only a current assignment exposes the incident point', () {
    AssignedIncident map(
      String? assignmentStatus, {
      String incidentStatus = 'dispatched',
    }) => mapApiToAssignedIncident(
      incidentJson: {
        'id': 'incident',
        'status': incidentStatus,
        'location': {
          'type': 'Point',
          'coordinates': [120.99, 14.59],
        },
      },
      assignmentId: assignmentStatus == null ? '' : 'assignment',
      assignmentJson: assignmentStatus == null
          ? null
          : {'status': assignmentStatus},
      updates: const [],
    );
    for (final status in ['assigned', 'accepted', 'en_route', 'on_scene']) {
      expect(map(status).currentMapPoint, (longitude: 120.99, latitude: 14.59));
    }
    for (final status in [null, 'cancelled', 'completed']) {
      expect(map(status).currentMapPoint, isNull);
    }
    expect(map('on_scene', incidentStatus: 'resolved').currentMapPoint, isNull);
    expect(
      map('accepted').copyWith(status: IncidentStatus.closed).currentMapPoint,
      isNull,
    );
  });

  test(
    'missing and malformed coordinates are never replaced by a fake pin',
    () {
      expect(incidentPointFromLocation(null), isNull);
      for (final coordinates in [
        [120.99],
        [14.59, 120.99],
        ['120.99', 14.59],
        [double.nan, 14.59],
      ]) {
        expect(
          incidentPointFromLocation({
            'type': 'Point',
            'coordinates': coordinates,
          }),
          isNull,
        );
      }
    },
  );
}
