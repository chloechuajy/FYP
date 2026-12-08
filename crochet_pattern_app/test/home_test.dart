// Widget tests for the home screen ("Your patterns"). Patterns and the
// signed-in user are passed in, so no Supabase is needed.

import 'package:crochet_pattern_app/data/pattern_repository.dart';
import 'package:crochet_pattern_app/screens/home_screen.dart';
import 'package:crochet_pattern_app/screens/purpose_screen.dart';
import 'package:crochet_pattern_app/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/find_text.dart';

Future<void> openHome(
  WidgetTester tester, {
  Future<List<PatternSummary>> Function()? load,
  Map<String, Object> saved = const {},
}) async {
  SharedPreferences.setMockInitialValues(saved);
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildTheme(),
      home: HomeScreen(
        loadPatterns: load ?? () async => [],
        currentUser: () => null,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('lists saved patterns with yarn, hook and a count', (
    tester,
  ) async {
    await openHome(
      tester,
      load: () async => [
        PatternSummary(
          id: '1',
          name: 'Bee body',
          hookSizeMm: 3.5,
          yarnWeightCategory: 'worsted',
          createdAt: DateTime(2026, 12, 3),
        ),
        const PatternSummary(id: '2', name: 'Frog hat', hookSizeMm: 4),
      ],
    );
    expect(findText('Your patterns'), findsOneWidget);
    expect(findText('Bee body'), findsOneWidget);
    expect(findText('Worsted · 3.5 mm hook'), findsOneWidget);
    expect(findText('3 Dec'), findsOneWidget);
    expect(findText('Frog hat'), findsOneWidget);
    expect(findText('2'), findsOneWidget); // count next to "Saved"
  });

  testWidgets('says so when nothing is saved yet', (tester) async {
    await openHome(tester);
    expect(
      findText(
        'Nothing saved yet. Start a pattern above, or open the sample and save it.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('a failed load shows a gentle message', (tester) async {
    await openHome(tester, load: () async => throw Exception('offline'));
    expect(
      findText('Couldn\'t load your patterns. Pull down to try again.'),
      findsOneWidget,
    );
  });

  testWidgets('the wording follows the intro answer', (tester) async {
    await openHome(tester, saved: {purposeKey: Purpose.check.name});
    expect(findText('Check a pattern'), findsOneWidget);
    expect(
      findText(
        'Type in a pattern round by round and frogless checks every count.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('with no answer it offers to start a new pattern', (
    tester,
  ) async {
    await openHome(tester);
    expect(findText('Start a new pattern'), findsOneWidget);
  });

  testWidgets('the new-pattern dialog asks for a name first', (tester) async {
    await openHome(tester);
    await tester.tap(findText('Start a new pattern'));
    await tester.pumpAndSettle();
    expect(findText('New pattern'), findsOneWidget);
    await tester.tap(findText('Create'));
    await tester.pumpAndSettle();
    expect(findText('Give the pattern a name.'), findsOneWidget);

    await tester.tap(findText('Cancel'));
    await tester.pumpAndSettle();
    expect(findText('New pattern'), findsNothing);
  });

  testWidgets('a guest sees that in the account menu', (tester) async {
    await openHome(tester);
    await tester.tap(find.byTooltip('Account'));
    await tester.pumpAndSettle();
    expect(findText('Looking around as a guest'), findsOneWidget);
    expect(findText('Sign out'), findsOneWidget);
  });
}
