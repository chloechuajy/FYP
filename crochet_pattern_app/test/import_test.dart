// Widget tests for importing a pasted pattern. The reader (normally the
// import-pattern function) and the saver are fakes, so no network is used.

import 'package:crochet_pattern_app/data/dummy_data.dart';
import 'package:crochet_pattern_app/models/pattern_models.dart';
import 'package:crochet_pattern_app/screens/import_screen.dart';
import 'package:crochet_pattern_app/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/find_text.dart';

Map<String, dynamic> _row(int from, String text, {int? to, int? count}) => {
  'from': from,
  'to': to ?? from,
  'text': text,
  'count': count,
  'note': null,
  'unclear': false,
};

Map<String, dynamic> _pattern(List<Map<String, dynamic>> parts) => {
  'title': 'Bee',
  'hook_mm': 3.5,
  'yarn_weight': 'worsted',
  'parts': parts,
};

Future<({List<CrochetPattern> saved, List<String> sent})> openImport(
  WidgetTester tester,
  Future<Map<String, dynamic>> Function() reply,
) async {
  // Tall, so the whole review list is built at once.
  tester.view.physicalSize = const Size(390 * 3, 2000 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final saved = <CrochetPattern>[];
  final sent = <String>[];
  await tester.pumpWidget(
    MaterialApp(
      theme: buildTheme(),
      home: ImportScreen(
        loadTypes: () async => dummyStitchTypes,
        reader: (text, stitches) {
          sent.add(text);
          return reply();
        },
        saver: (p) async => saved.add(p),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (saved: saved, sent: sent);
}

Future<void> pasteAndRead(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await tester.tap(findText('Read pattern'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a pattern that adds up can be saved straight away', (
    tester,
  ) async {
    final r = await openImport(
      tester,
      () async => _pattern([
        {
          'name': 'Body',
          'rounds': [
            _row(1, '6 sc', count: 6),
            _row(2, 'inc x6', count: 12),
            _row(3, '12 sc', to: 4, count: 12),
          ],
        },
      ]),
    );
    await pasteAndRead(tester, 'R1: 6 sc in MR (6)\nR2: inc x6 (12)');
    expect(r.sent, ['R1: 6 sc in MR (6)\nR2: inc x6 (12)']);

    expect(findText('Check and save'), findsOneWidget);
    expect(findText('Every count adds up'), findsOneWidget);
    expect(findText('R3–R4'), findsOneWidget);

    await tester.tap(findText('Save to my patterns'));
    await tester.pumpAndSettle();
    expect(r.saved.single.name, 'Bee');
    expect(r.saved.single.hookSizeMm, 3.5);
    expect(r.saved.single.rounds.map((x) => x.stitchCount), [6, 12, 12, 12]);
  });

  testWidgets('an unreadable round blocks saving until it is fixed', (
    tester,
  ) async {
    final r = await openImport(
      tester,
      () async => _pattern([
        {
          'name': 'Body',
          'rounds': [_row(1, '6 sc'), _row(2, 'bobble x6')],
        },
      ]),
    );
    await pasteAndRead(tester, 'some pattern');
    expect(findText('1 round to look at'), findsOneWidget);
    final save = find.widgetWithText(FilledButton, 'Save to my patterns');
    expect(tester.widget<FilledButton>(save).onPressed, isNull);

    // Fix round 2 in place.
    await tester.enterText(find.byType(TextField).last, 'inc x6');
    await tester.pumpAndSettle();
    expect(findText('Every count adds up'), findsOneWidget);
    expect(tester.widget<FilledButton>(save).onPressed, isNotNull);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(r.saved.single.rounds.last.stitchCount, 12);
  });

  testWidgets('a round that does not add up is flagged, but can be saved', (
    tester,
  ) async {
    final r = await openImport(
      tester,
      () async => _pattern([
        {
          'name': 'Body',
          'rounds': [
            _row(1, '6 sc'),
            _row(2, 'inc x6'),
            _row(3, '(2 sc, inc) x6'),
          ],
        },
      ]),
    );
    await pasteAndRead(tester, 'some pattern');
    expect(findText('1 round to look at'), findsOneWidget);
    expect(
      findText(
        'You can save with flagged rounds and fix them later in the builder.',
      ),
      findsOneWidget,
    );
    await tester.tap(findText('Save to my patterns'));
    await tester.pumpAndSettle();
    expect(r.saved, hasLength(1));
  });

  testWidgets('each part is saved as its own pattern', (tester) async {
    final r = await openImport(
      tester,
      () async => _pattern([
        {
          'name': 'Head',
          'rounds': [_row(1, '6 sc')],
        },
        {
          'name': 'Body',
          'rounds': [_row(1, '6 sc'), _row(2, 'inc x6')],
        },
      ]),
    );
    await pasteAndRead(tester, 'some pattern');
    expect(findText('Head'), findsOneWidget);
    await tester.tap(findText('Save 2 patterns'));
    await tester.pumpAndSettle();
    expect(r.saved.map((p) => p.name), ['Bee: Head', 'Bee: Body']);
  });

  testWidgets('a reading error is shown on the paste screen', (tester) async {
    await openImport(
      tester,
      () async => throw ImportException('Import isn\'t set up yet (API key).'),
    );
    await pasteAndRead(tester, 'some pattern');
    expect(findText('Import isn\'t set up yet (API key).'), findsOneWidget);
    expect(findText('Read pattern'), findsOneWidget);
  });

  testWidgets('text with no rounds in it says so', (tester) async {
    await openImport(tester, () async => _pattern([]));
    await pasteAndRead(tester, 'a recipe for soup');
    expect(
      findText(
        'No rounds found in that. Paste the part of the pattern with the rounds, like "R1: 6 sc in magic ring (6)".',
      ),
      findsOneWidget,
    );
  });

  testWidgets('pasting nothing asks for a pattern', (tester) async {
    final r = await openImport(tester, () async => _pattern([]));
    await tester.tap(findText('Read pattern'));
    await tester.pumpAndSettle();
    expect(findText('Paste a pattern first.'), findsOneWidget);
    expect(r.sent, isEmpty);
  });
}
