import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:responder_mobile/widgets/incident_live_viewer.dart';

void main() {
  testWidgets('Expand opens a rotatable viewer and back restores portrait', (
    tester,
  ) async {
    final orientations = <List<Object?>>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemChrome.setPreferredOrientations') {
        orientations.add(List<Object?>.from(call.arguments as List));
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: IncidentLiveViewer(incidentId: 'test-incident')),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Expand live video'));
    await tester.pumpAndSettle();

    expect(find.text('SOS live stream'), findsOneWidget);
    expect(orientations.last, [
      'DeviceOrientation.portraitUp',
      'DeviceOrientation.landscapeLeft',
      'DeviceOrientation.landscapeRight',
    ]);

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.byTooltip('Expand live video'), findsOneWidget);
    expect(orientations.last, ['DeviceOrientation.portraitUp']);
  });
}
