import 'package:firewatch_ui/firewatch_selection_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('selection expands, chooses and collapses', (tester) async {
    String? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => FireWatchSelectionField<String>(
              label: 'Status',
              options: const ['Open', 'Closed'],
              labelFor: (s) => s,
              valueLabel: selected,
              onSelected: (s) => setState(() => selected = s),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Select…'));
    await tester.pumpAndSettle();
    expect(find.text('Closed'), findsOneWidget);
    await tester.tap(find.text('Closed'));
    await tester.pumpAndSettle();
    expect(selected, 'Closed');
    expect(find.text('Open'), findsNothing);
    expect(find.text('Closed'), findsOneWidget);
  });

  testWidgets('search reports empty results and supports keyboard selection', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    String? selected;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => FireWatchSelectionField<String>(
              label: 'Search',
              controller: controller,
              options: controller.text.isEmpty
                  ? const []
                  : const ['Alpha', 'Beta'],
              labelFor: (s) => s,
              onQueryChanged: (_) => setState(() {}),
              onSelected: (s) => selected = s,
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    expect(find.textContaining('Type at least'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'ab');
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(selected, 'Alpha');
    expect(find.text('Beta'), findsNothing);
  });

  testWidgets('search displays no-results and error states', (tester) async {
    final controller = TextEditingController(text: 'missing');
    addTearDown(controller.dispose);
    String? error;
    late StateSetter update;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return FireWatchSelectionField<String>(
                label: 'Search',
                controller: controller,
                options: const [],
                labelFor: (s) => s,
                error: error,
                onSelected: (_) {},
              );
            },
          ),
        ),
      ),
    );
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    expect(find.textContaining('No results found'), findsOneWidget);
    update(() => error = 'Search failed');
    await tester.pumpAndSettle();
    expect(find.text('Search failed'), findsOneWidget);
    await tester.tap(find.byTooltip('Collapse suggestions'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No results found'), findsNothing);
  });
}
