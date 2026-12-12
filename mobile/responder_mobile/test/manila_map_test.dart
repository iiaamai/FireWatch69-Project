import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:responder_mobile/widgets/manila_map.dart';

void main() {
  for (final token in ['', 'sk.not-a-runtime-token']) {
    testWidgets(
      'shows fallback without a public token (empty: ${token.isEmpty})',
      (tester) async {
        dotenv.testLoad(fileInput: 'MAPBOX_ACCESS_TOKEN=$token');
        await tester.pumpWidget(const MaterialApp(home: ManilaMap()));
        expect(hasMapboxPublicToken, isFalse);
        expect(
          find.text('Map unavailable: Mapbox access is not configured'),
          findsOneWidget,
        );
      },
    );
  }
}
