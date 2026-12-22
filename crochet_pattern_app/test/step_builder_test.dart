// Widget tests for the step builder: typing a round, one-tap fixes, and
// folding identical rounds. Runs with no backend: stitch types fall back to
// the built-in list (sc, inc, dec).
// Run with: flutter test test/step_builder_test.dart

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:crochet_pattern_app/data/dummy_data.dart';
import 'package:crochet_pattern_app/screens/step_builder_screen.dart';
import 'package:crochet_pattern_app/theme.dart';

Future<void> openSample(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildTheme(),
      home: StepBuilderScreen(initialPattern: buildDummyPattern()),
    ),
  );
  await tester.pumpAndSettle();
  // With no backend a "using the built-in list" snackbar shows; let it go.
  await tester.pump(const Duration(seconds: 4));
  await tester.pumpAndSettle();
}

/// Opens "Type this round" for the active round, types [text], and uses it.
Future<void> typeRound(WidgetTester tester, String text) async {
  await tester.tap(find.byTooltip('Type this round'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField), text);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Use this round'));
  await tester.pumpAndSettle();
}

Future<void> nextRound(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Add round'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Add round'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('typing a round shows a live check, then fills the round', (
    tester,
  ) async {
    await openSample(tester);
    await nextRound(tester);

    await tester.tap(find.byTooltip('Type this round'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '(2 sc, inc');
    await tester.pumpAndSettle();
    expect(find.text('A bracket was opened but not closed.'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Use this round'),
          )
          .onPressed,
      isNull,
    );

    await tester.enterText(find.byType(TextField), '(2 sc, inc) x6');
    await tester.pumpAndSettle();
    expect(
      find.text('Works into all 18 stitches and makes 24.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Use this round'));
    await tester.pumpAndSettle();
    expect(find.text('(2 sc, inc) × 6'), findsOneWidget);
    expect(find.text('(24)'), findsOneWidget);
  });

  testWidgets('a round with too many stitches explains why and offers a fix', (
    tester,
  ) async {
    await openSample(tester);
    await nextRound(tester);
    await typeRound(tester, '20 sc');

    expect(
      find.textContaining('Works into 20 stitches, but round 3 only makes 18'),
      findsOneWidget,
    );
    await tester.ensureVisible(find.text('Take 2 off the end'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Take 2 off the end'));
    await tester.pumpAndSettle();
    expect(find.text('18 sc'), findsOneWidget);
    expect(find.text('Take 2 off the end'), findsNothing);
  });

  testWidgets('identical rounds fold into one row', (tester) async {
    await openSample(tester);
    for (var i = 0; i < 3; i++) {
      await nextRound(tester);
      await typeRound(tester, '18 sc');
    }
    // Rounds 4–6 are the same, but round 6 is being edited, so 4–5 fold.
    expect(find.text('2 rounds the same · tap to edit'), findsOneWidget);

    await tester.tap(find.text('2 rounds the same · tap to edit'));
    await tester.pumpAndSettle();
    // Editing round 4 leaves rounds 5–6 to fold instead.
    expect(find.text('2 rounds the same · tap to edit'), findsOneWidget);
    expect(find.text('R4'), findsOneWidget);
  });

  testWidgets('Materials tab catches broken rounds and jumps back to fix', (
    tester,
  ) async {
    await openSample(tester);
    await nextRound(tester);
    await typeRound(tester, '10 sc');
    await nextRound(tester);

    await tester.tap(find.text('Materials'));
    await tester.pumpAndSettle();
    expect(find.text('Round 4 needs fixing first'), findsOneWidget);
    await tester.tap(find.text('Go to Round 4'));
    await tester.pumpAndSettle();
    expect(find.text('10 sc'), findsOneWidget);
  });

  testWidgets('3D tab shows interactive stitch-by-stitch preview', (
    tester,
  ) async {
    await openSample(tester);
    await tester.tap(find.text('3D'));
    await tester.pumpAndSettle();
    expect(find.text('Highlight round'), findsOneWidget);
    expect(find.text('Reset'), findsOneWidget);
  });
}
