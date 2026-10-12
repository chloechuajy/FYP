// The materials calculator (Objective 3), data model spec revision 2.
// Every rule and number comes from data: stitch types give consumes/produces,
// stitch_calibration gives yarn, height and width per stitch.

import 'dart:math';

import '../models/pattern_models.dart';

// ---------------------------------------------------------------- errors

/// A pattern that cannot be crocheted as written.
/// [rule] is the validation rule that failed (V1-V7, see the data model spec).
class InvalidPatternException implements Exception {
  final String message;
  final String rule;
  InvalidPatternException(this.message, {this.rule = ''});
  @override
  String toString() => 'InvalidPatternException${rule.isEmpty ? '' : ' ($rule)'}: $message';
}

/// Thrown when an estimate needs a calibration value that doesn't exist yet.
class MissingCalibrationException implements Exception {
  final Set<String> stitches;
  MissingCalibrationException(this.stitches);
  @override
  String toString() => 'No calibration for: ${stitches.join(', ')}';
}

/// Finds the calibration row for a stitch type at the pattern's yarn and hook.
typedef CalibrationLookup = StitchCalibration? Function(StitchType stitchType);

// ---------------------------------------------------------------- counts + validation

class RoundStitchCount {
  final int roundNumber;
  final int consumedFromPrevious;
  final int produced;
  RoundStitchCount(this.roundNumber, this.consumedFromPrevious, this.produced);
}

/// Counts every round and enforces the validation rules:
///   V1  every round has at least one block; every repeat count >= 1
///   V2  round numbers run 1, 2, 3... with no gaps or duplicates
///   V3  round 1 works into the magic ring, so it has no consumption check
///   V4  round n works into exactly the stitches round n-1 made
///   V5  every round before the last makes at least one stitch
///   V7  a repeat group's blocks are consecutive; groups exist and are not empty
/// (V6, declared count, is deferred until declared_count is in the model.)
List<RoundStitchCount> stitchCountsPerRound(CrochetPattern pattern) {
  final results = <RoundStitchCount>[];
  int? previousProduced;

  for (var i = 0; i < pattern.rounds.length; i++) {
    final round = pattern.rounds[i];
    final n = round.roundNumber;

    if (n != i + 1) {
      throw InvalidPatternException(
        'Round numbers must run 1, 2, 3… but position ${i + 1} holds round $n.',
        rule: 'V2',
      );
    }
    if (round.blocks.isEmpty) {
      throw InvalidPatternException('Round $n has no stitches.', rule: 'V1');
    }
    if (round.blocks.any((b) => b.repeatCount < 1) ||
        round.groups.values.any((g) => g.repeatCount < 1)) {
      throw InvalidPatternException('Round $n has a repeat count below 1.', rule: 'V1');
    }
    _checkGroups(round);

    final c = round.counts;
    // V3: previousProduced is null for round 1, so the ring takes any count.
    if (previousProduced != null && c.consumed != previousProduced) {
      final which = c.consumed > previousProduced ? 'more' : 'fewer';
      throw InvalidPatternException(
        'Round $n works into ${c.consumed} stitches but round ${n - 1} made '
        '$previousProduced ($which than available).',
        rule: 'V4',
      );
    }
    if (c.produced < 1 && i < pattern.rounds.length - 1) {
      throw InvalidPatternException(
        'Round $n makes no stitches for round ${n + 1} to work into.',
        rule: 'V5',
      );
    }

    results.add(RoundStitchCount(n, c.consumed, c.produced));
    previousProduced = c.produced;
  }
  return results;
}

/// V7: a group's blocks sit next to each other, every group has blocks,
/// and every block's group exists.
void _checkGroups(PatternRound round) {
  final n = round.roundNumber;
  final finished = <String>{};
  String? current;
  for (final b in round.blocks) {
    final gid = b.groupId;
    if (gid != null && !round.groups.containsKey(gid)) {
      throw InvalidPatternException(
          'Round $n refers to a repeat group that does not exist.', rule: 'V7');
    }
    if (gid != current) {
      if (current != null) finished.add(current);
      if (gid != null && finished.contains(gid)) {
        throw InvalidPatternException(
            'Round $n: a repeat group is split by other stitches.', rule: 'V7');
      }
      current = gid;
    }
  }
  for (final id in round.groups.keys) {
    if (!round.blocks.any((b) => b.groupId == id)) {
      throw InvalidPatternException('Round $n: a repeat group is empty.', rule: 'V7');
    }
  }
}

int totalStitchCount(CrochetPattern pattern) {
  return stitchCountsPerRound(pattern).fold(0, (sum, r) => sum + r.produced);
}

// ---------------------------------------------------------------- warnings

class PatternWarning {
  final int roundNumber;
  final String code;
  final String message;
  const PatternWarning(this.roundNumber, this.code, this.message);
}

/// W2: increases/decreases bunched together instead of evenly spaced.
/// Advice only — never thrown.
List<PatternWarning> patternWarnings(CrochetPattern pattern) {
  final out = <PatternWarning>[];
  for (final round in pattern.rounds) {
    final seq = round.expandedSequence;
    final shaping = <int>[
      for (var i = 0; i < seq.length; i++)
        if (seq[i].isShaping) i,
    ];
    if (shaping.length < 2) continue;

    // Gaps wrap around: after the last shaping stitch comes the first one again.
    final gaps = <int>[
      for (var k = 0; k < shaping.length; k++)
        (shaping[(k + 1) % shaping.length] - shaping[k] + seq.length) % seq.length,
    ];
    final widest = gaps.reduce(max);
    final narrowest = gaps.reduce(min);
    if (widest - narrowest > 1) {
      out.add(PatternWarning(
        round.roundNumber,
        'W2',
        'Round ${round.roundNumber}: shaping stitches are bunched '
            '(gaps of $narrowest to $widest stitches); the piece may come out lopsided.',
      ));
    }
  }
  return out;
}

// ---------------------------------------------------------------- yarn

class YarnEstimate {
  final double metres;
  final double minMetres;
  final double maxMetres;
  final bool usesPlaceholders;
  const YarnEstimate(this.metres, this.minMetres, this.maxMetres, this.usesPlaceholders);
}

/// Yarn formula (spec, "Derived rules"):
///   Y = sum over rounds r, blocks b of  timesWorked(b) x y_b
/// where timesWorked = block repeat x group repeat and y_b is the calibrated
/// metres per stitch for b's stitch type at the pattern's yarn weight + hook.
/// The range adds the SDs linearly: one person's tension error is systematic,
/// so it doesn't cancel out across stitches.
YarnEstimate estimateYarn(CrochetPattern pattern, CalibrationLookup cal) {
  stitchCountsPerRound(pattern); // validate first
  var mean = 0.0;
  var spread = 0.0;
  var placeholders = false;
  final missing = <String>{};

  for (final round in pattern.rounds) {
    for (final b in round.blocks) {
      final c = cal(b.stitchType);
      final perStitch = c?.yarnMean;
      if (c == null || perStitch == null) {
        missing.add(b.stitchType.abbreviation);
        continue;
      }
      final n = round.timesWorked(b);
      mean += n * perStitch;
      spread += n * (c.yarnSd ?? 0.0);
      if (!c.measured) placeholders = true;
    }
  }
  if (missing.isNotEmpty) throw MissingCalibrationException(missing);
  return YarnEstimate(mean, mean - spread, mean + spread, placeholders);
}

// ---------------------------------------------------------------- dimensions

class DimensionEstimate {
  final double widthCm;
  final double heightCm;
  final double minHeightCm;
  final double maxHeightCm;
  final List<int> flatRounds; // radius jumped more than a stitch height: adds no height
  final bool usesPlaceholders; // true if any stitch size used is not yet measured
  const DimensionEstimate(this.widthCm, this.heightCm, this.minHeightCm,
      this.maxHeightCm, this.flatRounds, this.usesPlaceholders);
}

/// Stuffed, rotationally symmetric piece. Per round: circumference = sum of
/// stitch widths, radius = circumference / 2π, and the round rises by
/// sqrt(h² − Δr²). Mixed-height rounds give a min–max height range.
/// Candidate model — to be evaluated against measured pieces.
DimensionEstimate estimateDimensions(CrochetPattern pattern, CalibrationLookup cal) {
  stitchCountsPerRound(pattern); // validate first
  var prevRadius = 0.0;
  var maxRadius = 0.0;
  var z = 0.0, zMin = 0.0, zMax = 0.0;
  var placeholders = false;
  final flat = <int>[];

  for (final round in pattern.rounds) {
    var widthSum = 0.0;
    var heightSum = 0.0;
    var made = 0;
    var lowest = double.infinity;
    var tallest = 0.0;

    for (final b in round.blocks) {
      final c = cal(b.stitchType);
      final h = c?.heightMean;
      final w = c?.widthMean;
      if (h == null || w == null) {
        throw MissingCalibrationException({b.stitchType.abbreviation});
      }
      if (c != null && !c.measured) placeholders = true;
      final k = round.timesWorked(b) * b.stitchType.produces;
      if (k == 0) continue;
      widthSum += k * w;
      heightSum += k * h;
      lowest = min(lowest, h);
      tallest = max(tallest, h);
      made += k;
    }
    if (made == 0) continue;

    final radius = widthSum / (2 * pi);
    final dr = (radius - prevRadius).abs();
    double rise(double h) => dr >= h ? 0.0 : sqrt(h * h - dr * dr);
    if (dr >= tallest) flat.add(round.roundNumber);

    z += rise(heightSum / made);
    zMin += rise(lowest);
    zMax += rise(tallest);
    maxRadius = max(maxRadius, radius);
    prevRadius = radius;
  }

  // mm -> cm
  return DimensionEstimate(
      2 * maxRadius / 10, z / 10, zMin / 10, zMax / 10, flat, placeholders);
}

// ---------------------------------------------------------------- report

class PatternReport {
  final int totalStitches;
  final List<RoundStitchCount> perRound;
  final List<PatternWarning> warnings;
  final YarnEstimate? yarn;
  final String? yarnNote; // why there is no yarn estimate
  final DimensionEstimate? dimensions;
  final String? dimensionsNote; // why there is no dimension estimate

  PatternReport({
    required this.totalStitches,
    required this.perRound,
    required this.warnings,
    this.yarn,
    this.yarnNote,
    this.dimensions,
    this.dimensionsNote,
  });
}

/// Throws InvalidPatternException for a broken pattern. Missing calibration
/// doesn't throw: it becomes a note, so counts still show.
PatternReport buildReport(CrochetPattern pattern, CalibrationLookup cal) {
  final perRound = stitchCountsPerRound(pattern);

  YarnEstimate? yarn;
  String? yarnNote;
  try {
    yarn = estimateYarn(pattern, cal);
  } on MissingCalibrationException catch (e) {
    yarnNote = 'No yarn calibration yet for ${e.stitches.join(', ')} '
        'at this yarn weight and hook size.';
  }

  DimensionEstimate? dimensions;
  String? dimensionsNote;
  try {
    dimensions = estimateDimensions(pattern, cal);
  } on MissingCalibrationException catch (e) {
    dimensionsNote = 'No height/width calibration yet for ${e.stitches.join(', ')} '
        '(measured in the swatch experiment).';
  }

  return PatternReport(
    totalStitches: perRound.fold(0, (sum, r) => sum + r.produced),
    perRound: perRound,
    warnings: patternWarnings(pattern),
    yarn: yarn,
    yarnNote: yarnNote,
    dimensions: dimensions,
    dimensionsNote: dimensionsNote,
  );
}