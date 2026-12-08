// Unit tests for the calculator (Section 4.4 testing strategy).
// Run with: flutter test test/calculator_test.dart
//
// Validation tests are grouped by rule (V1-V7, see the data model spec);
// each one checks that the right rule fails, not just that something throws.

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:crochet_pattern_app/models/pattern_models.dart';
import 'package:crochet_pattern_app/calculator/calculator.dart';

// ---------------------------------------------------------------- test data

const stSc = StitchType(
  id: 'sc',
  abbreviation: 'sc',
  name: 'Single Crochet',
  consumes: 1,
  produces: 1,
);
const stInc = StitchType(
  id: 'inc',
  abbreviation: 'inc',
  name: 'Increase',
  consumes: 1,
  produces: 2,
);
const stDec = StitchType(
  id: 'dec',
  abbreviation: 'dec',
  name: 'Decrease',
  consumes: 2,
  produces: 1,
);
const stDc = StitchType(
  id: 'dc',
  abbreviation: 'dc',
  name: 'Double',
  consumes: 1,
  produces: 1,
);
const stHdc = StitchType(
  id: 'hdc',
  abbreviation: 'hdc',
  name: 'Half double',
  consumes: 1,
  produces: 1,
);
const stTr = StitchType(
  id: 'tr',
  abbreviation: 'tr',
  name: 'Treble',
  consumes: 1,
  produces: 1,
);
const stSlSt = StitchType(
  id: 'sl st',
  abbreviation: 'sl st',
  name: 'Slip stitch',
  consumes: 1,
  produces: 1,
);
const stCh = StitchType(
  id: 'ch',
  abbreviation: 'ch',
  name: 'Chain',
  consumes: 0,
  produces: 1,
);

/// Test-only stitch that makes nothing to work into (like a closing slip stitch).
const stClose = StitchType(
  id: 'close',
  abbreviation: 'close',
  name: 'Closing stitch',
  consumes: 1,
  produces: 0,
);

// ---------------------------------------------------------------- helpers

CrochetPattern _patternWithRounds(List<PatternRound> rounds) {
  return CrochetPattern(
    id: 'p1',
    name: 'Test Pattern',
    yarnWeightCategory: 'worsted',
    rounds: rounds,
  );
}

PatternRound _round(
  int n,
  List<StitchBlock> blocks, [
  Map<String, RepeatGroup>? groups,
]) => PatternRound(id: 'r$n', roundNumber: n, blocks: blocks, groups: groups);

StitchBlock _b(
  String id,
  StitchType st,
  int repeat,
  int order, [
  String? group,
]) => StitchBlock(
  id: id,
  stitchType: st,
  repeatCount: repeat,
  sequenceOrder: order,
  groupId: group,
);

/// R1: 6 sc, R2: 6 inc  -> 12 stitches ready for round 3.
List<PatternRound> _twelveStitchStart() => [
  _round(1, [_b('a', stSc, 6, 0)]),
  _round(2, [_b('b', stInc, 6, 0)]),
];

/// One round written as a single repeat group: (body) x times.
PatternRound _g(int n, int times, List<(StitchType, int)> body) => PatternRound(
  id: 'r$n',
  roundNumber: n,
  groups: {'g$n': RepeatGroup(id: 'g$n', repeatCount: times)},
  blocks: [
    for (var i = 0; i < body.length; i++)
      StitchBlock(
        id: 'r$n-$i',
        stitchType: body[i].$1,
        repeatCount: body[i].$2,
        sequenceOrder: i,
        groupId: 'g$n',
      ),
  ],
);

/// Crochet 3D's "Ball (L)" template (crochet3d.com yarn calculator):
/// 14 rounds, 300 stitches.
List<PatternRound> _ballL() => [
  _g(1, 1, [(stSc, 6)]),
  _g(2, 6, [(stInc, 1)]),
  _g(3, 6, [(stSc, 1), (stInc, 1)]),
  _g(4, 6, [(stSc, 2), (stInc, 1)]),
  _g(5, 6, [(stSc, 3), (stInc, 1)]),
  for (var n = 6; n <= 10; n++) _g(n, 1, [(stSc, 30)]),
  _g(11, 6, [(stSc, 3), (stDec, 1)]),
  _g(12, 6, [(stSc, 2), (stDec, 1)]),
  _g(13, 6, [(stSc, 1), (stDec, 1)]),
  _g(14, 6, [(stDec, 1)]),
];

/// Crochet 3D sphere calculator, 20 sts/10 cm preset (crochet3d.com):
/// widest round 48, 23 rounds, 768 stitches.
List<PatternRound> _sphere48() {
  final r = <PatternRound>[
    _g(1, 1, [(stSc, 6)]),
  ];
  for (var j = 2; j <= 8; j++) {
    r.add(_g(j, 6, [if (j > 2) (stSc, j - 2), (stInc, 1)]));
  }
  for (var j = 9; j <= 16; j++) {
    r.add(_g(j, 1, [(stSc, 48)]));
  }
  for (var k = 6; k >= 0; k--) {
    r.add(_g(r.length + 1, 6, [if (k > 0) (stSc, k), (stDec, 1)]));
  }
  return r;
}

/// Expects stitchCountsPerRound to fail on exactly this rule.
Matcher _failsRule(String rule) =>
    throwsA(isA<InvalidPatternException>().having((e) => e.rule, 'rule', rule));

// ---------------------------------------------------------------- tests

void main() {
  group('counting', () {
    test('increase round doubles the stitch count', () {
      final counts = stitchCountsPerRound(
        _patternWithRounds(_twelveStitchStart()),
      );
      expect(counts[1].consumedFromPrevious, 6);
      expect(counts[1].produced, 12);
    });

    test('group (sc, inc) x 6 after 12 stitches makes 18', () {
      final p = _patternWithRounds([
        ..._twelveStitchStart(),
        _round(
          3,
          [_b('c', stSc, 1, 0, 'g'), _b('d', stInc, 1, 1, 'g')],
          {'g': RepeatGroup(id: 'g', repeatCount: 6)},
        ),
      ]);
      final counts = stitchCountsPerRound(p);
      expect(counts[2].consumedFromPrevious, 12);
      expect(counts[2].produced, 18);
    });

    test('round.stitchCount counts stitches made, not instructions', () {
      final round = _round(2, [_b('b', stInc, 6, 0)]);
      expect(round.stitchCount, 12);
    });
  });

  group('spec conformance: stitch semantics table', () {
    // Mirrors "Stitch type semantics" in the data model spec.
    // sl st follows the 1 -> 1 convention; change here if you chose 1 -> 0.
    final spec = <(StitchType, int, int)>[
      (stSc, 1, 1),
      (stHdc, 1, 1),
      (stDc, 1, 1),
      (stTr, 1, 1),
      (stSlSt, 1, 1),
      (stInc, 1, 2),
      (stDec, 2, 1),
      (stCh, 0, 1),
    ];
    for (final (st, consumes, produces) in spec) {
      test('${st.abbreviation}: consumes $consumes, produces $produces', () {
        final c = _round(2, [_b('x', st, 6, 0)]).counts;
        expect(c.consumed, 6 * consumes);
        expect(c.produced, 6 * produces);
      });
    }
  });

  group('reference patterns (counts published by Crochet 3D)', () {
    test('Ball (L): 6-12-18-24-30 x6-24-18-12-6, 300 stitches', () {
      final p = _patternWithRounds(_ballL());
      expect(stitchCountsPerRound(p).map((c) => c.produced).toList(), [
        6,
        12,
        18,
        24,
        30,
        30,
        30,
        30,
        30,
        30,
        24,
        18,
        12,
        6,
      ]);
      expect(totalStitchCount(p), 300);
    });

    test('sphere to 48: 23 rounds, 768 stitches, widest 48', () {
      final counts = stitchCountsPerRound(_patternWithRounds(_sphere48()));
      expect(counts.length, 23);
      expect(counts.map((c) => c.produced).reduce(max), 48);
      expect(counts.fold(0, (sum, c) => sum + c.produced), 768);
    });

    test('a sphere has no W2 warnings (evenly spaced shaping)', () {
      expect(patternWarnings(_patternWithRounds(_sphere48())), isEmpty);
    });
  });

  group('V1 every round has stitches; repeat counts >= 1', () {
    test('empty round', () {
      expect(
        () => stitchCountsPerRound(_patternWithRounds([_round(1, [])])),
        _failsRule('V1'),
      );
    });

    test('block repeat count of 0', () {
      final p = _patternWithRounds([
        _round(1, [_b('a', stSc, 0, 0)]),
      ]);
      expect(() => stitchCountsPerRound(p), _failsRule('V1'));
    });

    test('negative block repeat count', () {
      final p = _patternWithRounds([
        _round(1, [_b('a', stSc, -3, 0)]),
      ]);
      expect(() => stitchCountsPerRound(p), _failsRule('V1'));
    });

    test('group repeat count of 0', () {
      final p = _patternWithRounds([
        _round(
          1,
          [_b('a', stSc, 6, 0, 'g')],
          {'g': RepeatGroup(id: 'g', repeatCount: 0)},
        ),
      ]);
      expect(() => stitchCountsPerRound(p), _failsRule('V1'));
    });
  });

  group('V2 round numbers run 1, 2, 3...', () {
    test('gap (1, 3)', () {
      final p = _patternWithRounds([
        _round(1, [_b('a', stSc, 6, 0)]),
        _round(3, [_b('b', stSc, 6, 0)]),
      ]);
      expect(() => stitchCountsPerRound(p), _failsRule('V2'));
    });

    test('duplicate (1, 1)', () {
      final p = _patternWithRounds([
        _round(1, [_b('a', stSc, 6, 0)]),
        _round(1, [_b('b', stSc, 6, 0)]),
      ]);
      expect(() => stitchCountsPerRound(p), _failsRule('V2'));
    });

    test('does not start at 1', () {
      final p = _patternWithRounds([
        _round(2, [_b('a', stSc, 6, 0)]),
      ]);
      expect(() => stitchCountsPerRound(p), _failsRule('V2'));
    });
  });

  group('V3 round 1 works into the magic ring', () {
    test('any first-round count is accepted (6 and 8 sc)', () {
      for (final n in [6, 8]) {
        final counts = stitchCountsPerRound(
          _patternWithRounds([
            _round(1, [_b('a', stSc, n, 0)]),
          ]),
        );
        expect(counts.single.produced, n);
      }
    });
  });

  group('V4 each round works into exactly the stitches made before it', () {
    test('impossible decrease: 4 dec needs 8 stitches, only 6 available', () {
      final p = _patternWithRounds([
        _round(1, [_b('a', stSc, 6, 0)]),
        _round(2, [_b('b', stDec, 4, 0)]),
      ]);
      expect(() => stitchCountsPerRound(p), _failsRule('V4'));
    });

    test('too many stitches worked (7 sc into 6)', () {
      final p = _patternWithRounds([
        _round(1, [_b('a', stSc, 6, 0)]),
        _round(2, [_b('b', stSc, 7, 0)]),
      ]);
      expect(() => stitchCountsPerRound(p), _failsRule('V4'));
    });

    test('too few stitches worked (4 sc into 6)', () {
      final p = _patternWithRounds([
        _round(1, [_b('a', stSc, 6, 0)]),
        _round(2, [_b('b', stSc, 4, 0)]),
      ]);
      expect(() => stitchCountsPerRound(p), _failsRule('V4'));
    });

    test('the error message names the round and both counts', () {
      final p = _patternWithRounds([
        _round(1, [_b('a', stSc, 6, 0)]),
        _round(2, [_b('b', stDec, 4, 0)]),
      ]);
      expect(
        () => stitchCountsPerRound(p),
        throwsA(
          isA<InvalidPatternException>().having(
            (e) => e.message,
            'message',
            allOf(contains('Round 2'), contains('8'), contains('6')),
          ),
        ),
      );
    });
  });

  group('V5 rounds before the last must make stitches', () {
    test('a round making 0 stitches before another round', () {
      final p = _patternWithRounds([
        _round(1, [_b('a', stSc, 6, 0)]),
        _round(2, [_b('b', stClose, 6, 0)]),
        _round(3, [_b('c', stSc, 1, 0)]),
      ]);
      expect(() => stitchCountsPerRound(p), _failsRule('V5'));
    });

    test('the last round may make 0 stitches (closing round)', () {
      final p = _patternWithRounds([
        _round(1, [_b('a', stSc, 6, 0)]),
        _round(2, [_b('b', stClose, 6, 0)]),
      ]);
      expect(stitchCountsPerRound(p).last.produced, 0);
    });
  });

  group('V7 repeat groups', () {
    test('a group split by another block', () {
      // (sc) x2, 2 sc, (sc) x2 -- totals 6, so only the split is wrong
      final p = _patternWithRounds([
        _round(1, [_b('a', stSc, 6, 0)]),
        _round(
          2,
          [
            _b('b', stSc, 1, 0, 'g'),
            _b('c', stSc, 2, 1),
            _b('d', stSc, 1, 2, 'g'),
          ],
          {'g': RepeatGroup(id: 'g', repeatCount: 2)},
        ),
      ]);
      expect(() => stitchCountsPerRound(p), _failsRule('V7'));
    });

    test('an empty group', () {
      final p = _patternWithRounds([
        _round(
          1,
          [_b('a', stSc, 6, 0)],
          {'g': RepeatGroup(id: 'g', repeatCount: 2)},
        ),
      ]);
      expect(() => stitchCountsPerRound(p), _failsRule('V7'));
    });

    test('a block pointing at a group that does not exist', () {
      final p = _patternWithRounds([
        _round(1, [_b('a', stSc, 6, 0, 'missing')]),
      ]);
      expect(() => stitchCountsPerRound(p), _failsRule('V7'));
    });
  });

  group('edge cases', () {
    test('empty pattern returns an empty list, no crash', () {
      final p = _patternWithRounds([]);
      expect(stitchCountsPerRound(p), isEmpty);
      expect(totalStitchCount(p), 0);
    });

    test('single round', () {
      final counts = stitchCountsPerRound(
        _patternWithRounds([
          _round(1, [_b('a', stSc, 6, 0)]),
        ]),
      );
      expect(counts.length, 1);
      expect(counts.single.produced, 6);
    });

    test('100+ rounds (120 x 12 sc) does not throw or hang', () {
      final p = _patternWithRounds([
        for (var n = 1; n <= 120; n++) _round(n, [_b('b$n', stSc, 12, 0)]),
      ]);
      expect(stitchCountsPerRound(p).length, 120);
      expect(totalStitchCount(p), 120 * 12);
    });

    test('reordered blocks give the same counts', () {
      List<int> producedFor(List<StitchBlock> round3) => stitchCountsPerRound(
        _patternWithRounds([..._twelveStitchStart(), _round(3, round3)]),
      ).map((c) => c.produced).toList();

      final scFirst = producedFor([_b('c', stSc, 6, 0), _b('d', stInc, 6, 1)]);
      final incFirst = producedFor([_b('d', stInc, 6, 0), _b('c', stSc, 6, 1)]);
      expect(incFirst, scFirst);
      expect(scFirst.last, 18);
    });

    test(
      'estimates validate first: an invalid pattern throws, not a number',
      () {
        final p = _patternWithRounds([
          _round(1, [_b('a', stSc, 6, 0)]),
          _round(2, [_b('b', stDec, 4, 0)]),
        ]);
        StitchCalibration? anything(StitchType st) => const StitchCalibration(
          stitchTypeId: 'x',
          yarnMean: 0.03,
          measured: true,
        );
        expect(() => estimateYarn(p, anything), _failsRule('V4'));
      },
    );
  });

  group('warnings (W2)', () {
    test('6 sc, 6 inc is flagged as bunched', () {
      final p = _patternWithRounds([
        ..._twelveStitchStart(),
        _round(3, [_b('c', stSc, 6, 0), _b('d', stInc, 6, 1)]),
      ]);
      final w = patternWarnings(p);
      expect(w.length, 1);
      expect(w.first.roundNumber, 3);
    });

    test('(sc, inc) x 6 is not flagged', () {
      final p = _patternWithRounds([
        ..._twelveStitchStart(),
        _round(
          3,
          [_b('c', stSc, 1, 0, 'g'), _b('d', stInc, 1, 1, 'g')],
          {'g': RepeatGroup(id: 'g', repeatCount: 6)},
        ),
      ]);
      expect(patternWarnings(p), isEmpty);
    });
  });

  group('estimateYarn', () {
    StitchCalibration? cal(StitchType st) => switch (st.abbreviation) {
      'sc' => const StitchCalibration(
        stitchTypeId: 'sc',
        yarnMean: 0.03,
        yarnSd: 0.003,
        measured: true,
      ),
      'inc' => const StitchCalibration(
        stitchTypeId: 'inc',
        yarnMean: 0.06,
        yarnSd: 0.006,
        measured: true,
      ),
      _ => null,
    };

    test('sums calibrated yarn and gives a range', () {
      final y = estimateYarn(_patternWithRounds(_twelveStitchStart()), cal);
      // 6 x 0.03 + 6 x 0.06 = 0.54 m; spread 6 x 0.003 + 6 x 0.006 = 0.054
      expect(y.metres, closeTo(0.54, 1e-9));
      expect(y.minMetres, closeTo(0.486, 1e-9));
      expect(y.maxMetres, closeTo(0.594, 1e-9));
      expect(y.usesPlaceholders, isFalse);
    });

    test('a stitch with no calibration throws', () {
      final p = _patternWithRounds([
        _round(1, [_b('a', stSc, 6, 0)]),
        _round(2, [_b('b', stDc, 6, 0)]),
      ]);
      expect(
        () => estimateYarn(p, cal),
        throwsA(isA<MissingCalibrationException>()),
      );
    });

    test('group repeats are counted: (sc, inc) x 6 adds 6 x (0.03 + 0.06)', () {
      final p = _patternWithRounds([
        ..._twelveStitchStart(),
        _round(
          3,
          [_b('c', stSc, 1, 0, 'g'), _b('d', stInc, 1, 1, 'g')],
          {'g': RepeatGroup(id: 'g', repeatCount: 6)},
        ),
      ]);
      // rounds 1-2: 0.54 m; round 3: 6 x 0.09 = 0.54 m
      expect(estimateYarn(p, cal).metres, closeTo(1.08, 1e-9));
    });

    test('placeholder values are flagged as unvalidated', () {
      StitchCalibration? placeholder(StitchType st) => const StitchCalibration(
        stitchTypeId: 'x',
        yarnMean: 0.03,
        measured: false,
      );
      final y = estimateYarn(
        _patternWithRounds(_twelveStitchStart()),
        placeholder,
      );
      expect(y.usesPlaceholders, isTrue);
      expect(y.minMetres, y.maxMetres); // no SD yet, so no range
    });
  });

  group('estimateDimensions', () {
    StitchCalibration? cal(StitchType st) => switch (st.abbreviation) {
      'sc' => const StitchCalibration(
        stitchTypeId: 'sc',
        heightMean: 5,
        widthMean: 5,
        measured: true,
      ),
      'dc' => const StitchCalibration(
        stitchTypeId: 'dc',
        heightMean: 15,
        widthMean: 5,
        measured: true,
      ),
      _ => null,
    };

    test('a straight tube rises one stitch height per round', () {
      final p = _patternWithRounds([
        for (var n = 1; n <= 10; n++) _round(n, [_b('b$n', stSc, 12, 0)]),
      ]);
      final d = estimateDimensions(p, cal);
      // round 1 jumps from radius 0 (flat); rounds 2-10 rise 5 mm each = 45 mm
      expect(d.heightCm, closeTo(4.5, 1e-9));
      expect(d.widthCm, closeTo(2 * 12 * 5 / (2 * pi) / 10, 1e-9));
      expect(d.flatRounds, [1]);
    });

    test('a mixed sc/dc round gives a height range', () {
      final p = _patternWithRounds([
        _round(1, [_b('a', stSc, 12, 0)]),
        _round(2, [_b('b', stSc, 6, 0), _b('c', stDc, 6, 1)]),
      ]);
      final d = estimateDimensions(p, cal);
      expect(d.heightCm, closeTo(1.0, 1e-9)); // mean of 5 and 15 mm
      expect(d.minHeightCm, closeTo(0.5, 1e-9));
      expect(d.maxHeightCm, closeTo(1.5, 1e-9));
    });

    test('measured sizes are not flagged', () {
      final p = _patternWithRounds([
        _round(1, [_b('a', stSc, 12, 0)]),
      ]);
      expect(estimateDimensions(p, cal).usesPlaceholders, isFalse);
    });

    test('placeholder sizes are flagged as unvalidated', () {
      StitchCalibration? placeholder(StitchType st) => const StitchCalibration(
        stitchTypeId: 'x',
        heightMean: 5,
        widthMean: 5,
        measured: false,
      );
      final p = _patternWithRounds([
        _round(1, [_b('a', stSc, 12, 0)]),
      ]);
      expect(estimateDimensions(p, placeholder).usesPlaceholders, isTrue);
    });

    test('missing height/width throws MissingCalibrationException', () {
      StitchCalibration? yarnOnly(StitchType st) => const StitchCalibration(
        stitchTypeId: 'x',
        yarnMean: 0.03,
        measured: false,
      );
      final p = _patternWithRounds([
        _round(1, [_b('a', stSc, 6, 0)]),
      ]);
      expect(
        () => estimateDimensions(p, yarnOnly),
        throwsA(isA<MissingCalibrationException>()),
      );
    });
  });
}
