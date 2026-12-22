// Widget tests for the home screen ("Your patterns"). Patterns and the
// signed-in user are passed in, so no Supabase is needed.

import 'package:crochet_pattern_app/data/dummy_data.dart';
import 'package:crochet_pattern_app/data/pattern_repository.dart';
import 'package:crochet_pattern_app/models/pattern_models.dart';
import 'package:crochet_pattern_app/screens/app_shell.dart';
import 'package:crochet_pattern_app/screens/home_screen.dart';
import 'package:crochet_pattern_app/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/find_text.dart';

Future<void> openHome(
  WidgetTester tester, {
  Future<List<PatternSummary>> Function()? load,
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildTheme(),
      home: HomeScreen(loadPatterns: load ?? () async => []),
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
    expect(findText('Pattern Library'), findsOneWidget);
    // Appears in both the Resume banner and the All library grid.
    expect(findText('Bee body'), findsNWidgets(2));
    expect(findText('Worsted · 3.5 mm hook'), findsOneWidget);
    expect(findText('3 Dec'), findsOneWidget);
    expect(findText('Frog hat'), findsOneWidget);
    expect(findText('In progress'), findsWidgets);
  });

  testWidgets('says so when nothing is saved yet', (tester) async {
    await openHome(tester);
    expect(
      findText(
        'Your library is empty. Tap + to start a pattern, or import one.',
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

  group('tabs', () {
    final saved = <CrochetPattern>[];

    Future<void> openShell(WidgetTester tester) async {
      saved.clear();
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(),
          home: AppShell(
            loadPatterns: () async => [],
            currentUser: () => null,
            loadStitchTypes: () async => dummyStitchTypes,
            importReader: (text, stitches) async => {
              'title': 'Ball',
              'hook_mm': null,
              'yarn_weight': 'unknown',
              'parts': [
                {
                  'name': 'Ball',
                  'rounds': [
                    {
                      'from': 1,
                      'to': 1,
                      'text': '6 sc',
                      'count': 6,
                      'note': null,
                      'unclear': false,
                    },
                  ],
                },
              ],
            },
            savePattern: (p) async => saved.add(p),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('opens on Patterns', (tester) async {
      await openShell(tester);
      expect(findText('Pattern Library'), findsOneWidget);
    });

    testWidgets('Profile opens the stitch guide and back again', (tester) async {
      await openShell(tester);
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      await tester.tap(findText('Stitch guide'));
      await tester.pumpAndSettle();
      expect(findText('Single crochet'), findsOneWidget);
      expect(findText('UK dc'), findsOneWidget);

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Patterns'));
      await tester.pumpAndSettle();
      expect(findText('Pattern Library'), findsOneWidget);
    });

    testWidgets('Profile shows a guest, defaults, and offers sign out', (
      tester,
    ) async {
      await openShell(tester);
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      expect(findText('Guest'), findsOneWidget);
      expect(findText('Default hook'), findsOneWidget);
      expect(findText('Default yarn'), findsOneWidget);
      expect(findText('Sign out'), findsOneWidget);
    });

    testWidgets('Counter tab shows empty state when no saved projects exist', (
      tester,
    ) async {
      await openShell(tester);
      await tester.tap(find.text('Counter'));
      await tester.pumpAndSettle();
      expect(findText('No projects to count yet'), findsOneWidget);
    });

    testWidgets('New (+) offers tiles and starter shapes', (tester) async {
      await openShell(tester);
      await tester.tap(find.byTooltip('New'));
      await tester.pumpAndSettle();
      expect(findText('Blank'), findsOneWidget);
      expect(findText('Import'), findsOneWidget);
      expect(findText('Project'), findsOneWidget);
      expect(findText('Start from a shape'), findsOneWidget);
      expect(findText('Sphere'), findsOneWidget);
      expect(findText('Cone'), findsOneWidget);
      expect(findText('Flat circle'), findsOneWidget);
    });

    testWidgets('starting a blank pattern asks for a name', (tester) async {
      await openShell(tester);
      await tester.tap(find.byTooltip('New'));
      await tester.pumpAndSettle();
      await tester.tap(findText('Blank'));
      await tester.pumpAndSettle();
      expect(findText('New pattern'), findsOneWidget);
      await tester.tap(findText('Create'));
      await tester.pumpAndSettle();
      expect(findText('Give the pattern a name.'), findsOneWidget);

      await tester.tap(findText('Cancel'));
      await tester.pumpAndSettle();
      // Cancelling keeps you on the New screen rather than jumping to Patterns.
      expect(findText('Start from a shape'), findsOneWidget);
    });

    testWidgets('importing saves and lands back on Patterns', (tester) async {
      await openShell(tester);
      await tester.tap(find.byTooltip('New'));
      await tester.pumpAndSettle();
      await tester.tap(findText('Import'));
      await tester.pumpAndSettle();
      expect(findText('Import pattern'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'R1: 6 sc in MR');
      await tester.tap(findText('Read pattern'));
      await tester.pumpAndSettle();
      await tester.tap(findText('Save to my patterns'));
      await tester.pumpAndSettle();
      expect(saved.single.name, 'Ball');
      expect(findText('Pattern Library'), findsOneWidget);
    });
  });
}
