import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resident_mobile/app.dart';
import 'package:resident_mobile/config/env_bootstrap.dart';

void main() {
  setUpAll(() async {
    await bootstrapEnv();
  });

  testWidgets('Resident login screen smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const ResidentApp());
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Log in'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Log in'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Continue as Guest'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Continue as Guest'), findsOneWidget);
    expect(find.text('FireWatch 69'), findsWidgets);
  });
}
