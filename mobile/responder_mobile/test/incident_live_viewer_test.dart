import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:responder_mobile/widgets/incident_live_viewer.dart';

void main() {
  testWidgets('Live status pulses and puts duration on a separate line', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ResponderLiveStatus(isLive: true, durationLabel: '01:23'),
        ),
      ),
    );
    final dot = find.byKey(const ValueKey('responder-live-dot'));
    final label = find.text('LIVE');
    final duration = find.text('01:23');
    expect(tester.getCenter(dot).dx, lessThan(tester.getCenter(label).dx));
    expect(
      tester.getTopLeft(duration).dy,
      greaterThan(tester.getTopLeft(label).dy),
    );

    final initial = tester.widget<FadeTransition>(dot).opacity.value;
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.widget<FadeTransition>(dot).opacity.value, isNot(initial));
  });

  testWidgets('Reduced motion keeps the live dot solid', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: Scaffold(
            body: ResponderLiveStatus(isLive: true, durationLabel: '01:23'),
          ),
        ),
      ),
    );
    final dot = find.byKey(const ValueKey('responder-live-dot'));
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.widget<FadeTransition>(dot).opacity.value, 1);
  });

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
    expect(find.byType(AppBar), findsNothing);
    expect(find.text('--:--'), findsOneWidget);
    expect(find.text('LIVE'), findsNothing);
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
