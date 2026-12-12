import 'dart:async';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resident_mobile/models/models.dart';
import 'package:resident_mobile/services/http_client.dart';
import 'package:resident_mobile/services/incident_api_service.dart';
import 'package:resident_mobile/state/resident_app_state.dart';
import 'package:resident_mobile/utils/incident_api_map.dart';

class _GuestIncidentApi extends IncidentApiService {
  final response = Completer<GuestReportResult>();
  int submissions = 0;

  @override
  Future<GuestReportResult> submitGuestReport(ReportDraft draft) {
    submissions++;
    return response.future;
  }
}

GuestReportResult _serverReceipt(String code) => GuestReportResult(
  incident: mapApiIncidentToUi({'id': 'sos-1', 'incidentCode': code}),
  liveCredential: null,
);

void main() {
  const draft = ReportDraft(location: '', mapPoint: (longitude: 120.97, latitude: 14.61));

  setUp(() {
    dotenv.testLoad(fileInput: 'USE_MOCK=false');
  });

  test('one submission stays in flight until the server returns its receipt', () async {
    final api = _GuestIncidentApi();
    final app = ResidentAppState(incidentApi: api)..role = AppRole.guest;
    addTearDown(app.dispose);

    final firstTap = app.startReport(draft);
    final secondTap = await app.startReport(draft);
    expect(api.submissions, 1);
    expect(secondTap.receipt, isNull);
    expect(app.myIncident, isNull);

    api.response.complete(_serverReceipt('FW69-TEST-1'));
    final result = await firstTap;
    expect(result.receipt?.incidentCode, 'FW69-TEST-1');
    expect(result.unconfirmed, isFalse);
    expect(app.myIncident?.incidentCode, 'FW69-TEST-1');
  });

  test('no incident code means no confirmed receipt', () async {
    final api = _GuestIncidentApi();
    final app = ResidentAppState(incidentApi: api)..role = AppRole.guest;
    addTearDown(app.dispose);

    final pending = app.startReport(draft);
    api.response.complete(_serverReceipt(''));
    final result = await pending;
    expect(result.receipt, isNull);
    expect(result.unconfirmed, isTrue);
    expect(app.myIncident, isNull);
  });

  for (final status in [400, 500]) {
    test('HTTP $status does not display a receipt', () async {
      final api = _GuestIncidentApi();
      final app = ResidentAppState(incidentApi: api)..role = AppRole.guest;
      addTearDown(app.dispose);

      final pending = app.startReport(draft);
      api.response.completeError(ApiException('Test failure', statusCode: status));
      final result = await pending;
      expect(result.receipt, isNull);
      expect(result.unconfirmed, status == 500);
      expect(app.myIncident, isNull);
    });
  }
}
