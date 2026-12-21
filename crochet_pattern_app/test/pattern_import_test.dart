// Unit tests for reading an imported pattern back and checking its rounds.

import 'package:crochet_pattern_app/data/dummy_data.dart';
import 'package:crochet_pattern_app/import/pattern_import.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  var n = 0;
  String newId() => 'id${n++}';

  ImportedPattern fromRounds(List<Map<String, dynamic>> rounds) =>
      ImportedPattern.fromJson({
        'title': 'Ball',
        'hook_mm': 3.5,
        'yarn_weight': 'worsted',
        'parts': [
          {'name': 'Ball', 'rounds': rounds},
        ],
      });

  Map<String, dynamic> row(
    int from,
    String text, {
    int? to,
    int? count,
    String? note,
    bool unclear = false,
  }) => {
    'from': from,
    'to': to ?? from,
    'text': text,
    'count': count,
    'note': note,
    'unclear': unclear,
  };

  test('reads the JSON the function sends back', () {
    final p = ImportedPattern.fromJson({
      'title': 'Bee',
      'hook_mm': null,
      'yarn_weight': 'unknown',
      'parts': [
        {
          'name': 'Body',
          'rounds': [row(1, '6 sc', count: 6, note: 'in magic ring')],
        },
        {'name': 'Empty', 'rounds': []},
      ],
    });
    expect(p.title, 'Bee');
    expect(p.hookMm, isNull);
    expect(p.yarnWeight, isNull);
    expect(p.parts.map((x) => x.name), ['Body']); // empty parts dropped
    expect(p.parts.single.rows.single.note, 'in magic ring');
    expect(p.parts.single.rows.single.label, 'R1');
  });

  test('rounds that add up are fine, with their totals', () {
    final p = fromRounds([
      row(1, '6 sc', count: 6),
      row(2, 'inc x6', count: 12),
      row(3, '(sc, inc) x6', count: 18),
    ]);
    final r = reviewRows(p.parts.single.rows, dummyStitchTypes, newId);
    expect(r.map((x) => x.status), everyElement(RowStatus.fine));
    expect(r.last.message, '18 stitches');
  });

  test('a round that works into the wrong number of stitches is flagged', () {
    final p = fromRounds([
      row(1, '6 sc'),
      row(2, 'inc x6'),
      row(3, '(2 sc, inc) x6'), // works into 18, but R2 made 12
    ]);
    final r = reviewRows(p.parts.single.rows, dummyStitchTypes, newId);
    expect(r[2].status, RowStatus.problem);
    expect(r[2].message, contains('round 2 only makes 12'));
  });

  test('a stated total that doesn\'t match is flagged', () {
    final p = fromRounds([row(1, '6 sc', count: 7)]);
    final r = reviewRows(p.parts.single.rows, dummyStitchTypes, newId);
    expect(r.single.status, RowStatus.problem);
    expect(r.single.message, 'The pattern says 7, but this makes 6 stitches.');
  });

  test('an unreadable round blocks the checks below it until fixed', () {
    final p = fromRounds([
      row(1, '6 sc'),
      row(2, 'bobble x6'),
      row(3, '(sc, inc) x6'),
    ]);
    final rows = p.parts.single.rows;
    var r = reviewRows(rows, dummyStitchTypes, newId);
    expect(r[1].status, RowStatus.unreadable);
    expect(r[1].message, contains('"bobble" is not a stitch I know'));
    expect(r[2].status, RowStatus.waiting);

    rows[1].text = 'inc x6';
    r = reviewRows(rows, dummyStitchTypes, newId);
    expect(r.map((x) => x.status), everyElement(RowStatus.fine));
  });

  test('a range of rounds is checked round by round', () {
    final p = fromRounds([
      row(1, '6 sc'),
      row(2, 'inc x6'),
      row(3, '12 sc', to: 6),
    ]);
    final rows = p.parts.single.rows;
    expect(rows[2].label, 'R3–R6');
    final r = reviewRows(rows, dummyStitchTypes, newId);
    expect(r[2].status, RowStatus.fine);
  });

  test('a part becomes a pattern with the ranges written out', () {
    final p = fromRounds([
      row(1, '6 sc'),
      row(2, 'inc x6'),
      row(3, '(sc, inc) x6', to: 4),
    ]);
    final pattern = partToPattern(
      part: p.parts.single,
      name: 'Ball',
      hookMm: p.hookMm,
      yarnWeight: p.yarnWeight,
      types: dummyStitchTypes,
      newId: newId,
    );
    expect(pattern.name, 'Ball');
    expect(pattern.hookSizeMm, 3.5);
    expect(pattern.yarnWeightCategory, 'worsted');
    expect(pattern.rounds.map((r) => r.roundNumber), [1, 2, 3, 4]);
    expect(pattern.rounds.map((r) => r.stitchCount), [6, 12, 18, 18]);
    // The repeated round is its own copy, not the same object.
    expect(identical(pattern.rounds[2], pattern.rounds[3]), isFalse);
    expect(pattern.rounds[3].groups.length, 1);
  });
}
