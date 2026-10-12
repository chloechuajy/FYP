// Unit tests for the calculator (Section 4.4 testing strategy).
// Run with: flutter test test/calculator_test.dart

import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:crochet_pattern_app/models/pattern_models.dart';
import 'package:crochet_pattern_app/calculator/calculator.dart';

// ---------------------------------------------------------------- test data

const stSc = StitchType(
  id: 'sc', abbreviation: 'sc', name: 'Single Crochet',
  consumes: 1, produces: 1,
  heightFactor: 1.0, yarnConsumptionFactor: 1.0,
);
const stInc = StitchType(
  id: 'inc', abbreviation: 'inc', name: 'Increase',
  consumes: 1, produces: 2,
  heightFactor: 1.0, yarnConsumptionFactor: 1.9,
);
const stDec = StitchType(
  id: 'dec', abbreviation: 'dec', name: 'Decrease',
  consumes: 2, produces: 1,
  heightFactor: 1.0, yarnConsumptionFactor: 1.6,
);
const stDc = StitchType(
  id: 'dc', abbreviation: 'dc', name: 'Double',
  consumes: 1, produces: 1,
);

// ---------------------------------------------------------------- helpers

CrochetPattern _patternWithRounds(List<PatternRound> rounds) {
  return CrochetPattern(
    id: 'p1', name: 'Test Pattern',
    yarnWeightCategory: 'worsted', rounds: rounds,
  );
}

PatternRound _round(int n, List<StitchBlock> blocks, [Map<String, RepeatGroup>? groups]) =>
    PatternRound(id: 'r$n', roundNumber: n, blocks: blocks, groups: groups);

StitchBlock _b(String id, StitchType st, int repeat, int order, [String? group]) =>
    StitchBlock(id: id, stitchType: st, repeatCount: repeat, sequenceOrder: order, groupId: group);

/// R1: 6 sc, R2: 6 inc  -> 12 stitches ready for round 3.
List<PatternRound> _twelveStitchStart() => [
      _round(1, [_b('a', stSc, 6, 0)]),
      _round(2, [_b('b', stInc, 6, 0)]),
    ];

// ---------------------------------------------------------------- tests

void main() {
  group('stitchCountsPerRound', () {
    test('empty pattern returns an empty list, no crash', () {
      final pattern = _patternWithRounds([]);
      expect(stitchCountsPerRound(pattern), isEmpty);
      expect(totalStitchCount(pattern), 0);
    });

    test('single round with 6 sc produces 6 (first round)', () {
      final pattern = _patternWithRounds([
        PatternRound(id: 'r1', roundNumber: 1, blocks: [
          StitchBlock(id: 'b1', stitchType: stSc, repeatCount: 6, sequenceOrder: 0),
        ]),
      ]);
      final counts = stitchCountsPerRound(pattern);
      expect(counts.length, 1);
      expect(counts.first.produced, 6);
      expect(counts.first.consumedFromPrevious, 6);
    });

    test('increase round correctly doubles stitch count', () {
      final pattern = _patternWithRounds([
        PatternRound(id: 'r1', roundNumber: 1, blocks: [
          StitchBlock(id: 'b1', stitchType: stSc, repeatCount: 6, sequenceOrder: 0),
        ]),
        PatternRound(id: 'r2', roundNumber: 2, blocks: [
          StitchBlock(id: 'b2', stitchType: stInc, repeatCount: 6, sequenceOrder: 0),
        ]),
      ]);
      final counts = stitchCountsPerRound(pattern);
      expect(counts[1].consumedFromPrevious, 6); // 6 inc consumes 6 from prior round
      expect(counts[1].produced, 12); // 6 inc produces 12
    });

    test('a decrease that over-consumes the previous round throws', () {
      final pattern = _patternWithRounds([
        PatternRound(id: 'r1', roundNumber: 1, blocks: [
          StitchBlock(id: 'b1', stitchType: stSc, repeatCount: 6, sequenceOrder: 0),
        ]),
        PatternRound(id: 'r2', roundNumber: 2, blocks: [
          // 6 decreases would consume 12 stitches, but round 1 only produced 6.
          StitchBlock(id: 'b2', stitchType: stDec, repeatCount: 6, sequenceOrder: 0),
        ]),
      ]);
      expect(() => stitchCountsPerRound(pattern), throwsA(isA<InvalidPatternException>()));
    });

    test('large synthetic pattern (100+ rounds) does not throw or hang', () {
      final rounds = List.generate(120, (i) => PatternRound(
            id: 'r$i', roundNumber: i + 1, blocks: [
              StitchBlock(id: 'b$i', stitchType: stSc, repeatCount: 12, sequenceOrder: 0),
            ],
          ));
      final pattern = _patternWithRounds(rounds);
      final counts = stitchCountsPerRound(pattern);
      expect(counts.length, 120);
      expect(totalStitchCount(pattern), 120 * 12);
    });

    test('round.stitchCount counts stitches made, not instructions', () {
      final round = PatternRound(id: 'r2', roundNumber: 2, blocks: [
        StitchBlock(id: 'b1', stitchType: stInc, repeatCount: 6, sequenceOrder: 0),
      ]);
      expect(round.stitchCount, 12);
    });
  });

  group('validation', () {
    test('under-consumption throws (V4)', () {
      final p = _patternWithRounds([
        _round(1, [_b('a', stSc, 6, 0)]),
        _round(2, [_b('b', stSc, 4, 0)]),
      ]);
      expect(() => stitchCountsPerRound(p), throwsA(isA<InvalidPatternException>()));
    });

    test('round-number gap throws (V2)', () {
      final p = _patternWithRounds([
        _round(1, [_b('a', stSc, 6, 0)]),
        _round(3, [_b('b', stSc, 6, 0)]),
      ]);
      expect(() => stitchCountsPerRound(p), throwsA(isA<InvalidPatternException>()));
    });

    test('empty round throws (V1)', () {
      final p = _patternWithRounds([_round(1, [])]);
      expect(() => stitchCountsPerRound(p), throwsA(isA<InvalidPatternException>()));
    });

    test('group (sc, inc) x 6 after 12 stitches makes 18', () {
      final p = _patternWithRounds([
        ..._twelveStitchStart(),
        _round(3, [_b('c', stSc, 1, 0, 'g'), _b('d', stInc, 1, 1, 'g')],
            {'g': RepeatGroup(id: 'g', repeatCount: 6)}),
      ]);
      final counts = stitchCountsPerRound(p);
      expect(counts[2].consumedFromPrevious, 12);
      expect(counts[2].produced, 18);
    });

    test('a group split by another block throws (V7)', () {
      // (sc) x2, 2 sc, (sc) x2 -- totals 6, so only the split is wrong
      final p = _patternWithRounds([
        _round(1, [_b('a', stSc, 6, 0)]),
        _round(2, [_b('b', stSc, 1, 0, 'g'), _b('c', stSc, 2, 1), _b('d', stSc, 1, 2, 'g')],
            {'g': RepeatGroup(id: 'g', repeatCount: 2)}),
      ]);
      expect(() => stitchCountsPerRound(p), throwsA(isA<InvalidPatternException>()));
    });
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
        _round(3, [_b('c', stSc, 1, 0, 'g'), _b('d', stInc, 1, 1, 'g')],
            {'g': RepeatGroup(id: 'g', repeatCount: 6)}),
      ]);
      expect(patternWarnings(p), isEmpty);
    });
  });

  group('estimateYarn', () {
    StitchCalibration? cal(StitchType st) => switch (st.abbreviation) {
          'sc' => const StitchCalibration(
              stitchTypeId: 'sc', yarnMean: 0.03, yarnSd: 0.003, measured: true),
          'inc' => const StitchCalibration(
              stitchTypeId: 'inc', yarnMean: 0.06, yarnSd: 0.006, measured: true),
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
      expect(() => estimateYarn(p, cal), throwsA(isA<MissingCalibrationException>()));
    });
  });

  group('estimateDimensions', () {
    StitchCalibration? cal(StitchType st) => switch (st.abbreviation) {
          'sc' => const StitchCalibration(
              stitchTypeId: 'sc', heightMean: 5, widthMean: 5, measured: true),
          'dc' => const StitchCalibration(
              stitchTypeId: 'dc', heightMean: 15, widthMean: 5, measured: true),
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
  });
}