// Dart-side mirror of the Supabase schema (data model spec, revision 2).

class StitchType {
  final String id;
  final String abbreviation;
  final String name;
  final String? ukName;
  final String? baseStitchId;

  /// Stitches used from the round below.
  final int consumes;

  /// Stitches created for the next round to work into.
  final int produces;

  // TEMPORARY: still used by the old yarn calculation. Removed in Step 5/9.
  final double heightFactor;
  final double yarnConsumptionFactor;

  const StitchType({
    required this.id,
    required this.abbreviation,
    required this.name,
    this.ukName,
    this.baseStitchId,
    required this.consumes,
    required this.produces,
    this.heightFactor = 1.0,
    this.yarnConsumptionFactor = 1.0,
  });

  /// True for increases and decreases (anything that changes the count).
  bool get isShaping => consumes != produces;

  factory StitchType.fromMap(Map<String, dynamic> map) {
    return StitchType(
      id: map['id'] as String,
      abbreviation: map['abbreviation'] as String,
      name: map['name'] as String,
      ukName: map['uk_name'] as String?,
      baseStitchId: map['base_stitch_id'] as String?,
      consumes: map['consumes'] as int,
      produces: map['produces'] as int,
      heightFactor: (map['height_factor'] as num?)?.toDouble() ?? 1.0,
      yarnConsumptionFactor:
          (map['yarn_consumption_factor'] as num?)?.toDouble() ?? 1.0,
    );
  }
}

/// One row of stitch_calibration: measured (or placeholder) physical values
/// for one stitch type at one yarn weight and hook size.
class StitchCalibration {
  final String stitchTypeId;
  final double? yarnMean; // metres per stitch
  final double? yarnSd;
  final double? heightMean; // mm
  final double? heightSd;
  final double? widthMean; // mm
  final double? widthSd;
  final bool measured; // false = placeholder, not yet validated

  const StitchCalibration({
    required this.stitchTypeId,
    this.yarnMean,
    this.yarnSd,
    this.heightMean,
    this.heightSd,
    this.widthMean,
    this.widthSd,
    required this.measured,
  });

  static double? _toDouble(Object? v) => (v as num?)?.toDouble();

  factory StitchCalibration.fromMap(Map<String, dynamic> map) {
    return StitchCalibration(
      stitchTypeId: map['stitch_type_id'] as String,
      yarnMean: _toDouble(map['yarn_per_stitch_mean']),
      yarnSd: _toDouble(map['yarn_per_stitch_sd']),
      heightMean: _toDouble(map['height_mm_mean']),
      heightSd: _toDouble(map['height_mm_sd']),
      widthMean: _toDouble(map['width_mm_mean']),
      widthSd: _toDouble(map['width_mm_sd']),
      measured: map['source'] == 'measured',
    );
  }
}

/// A one-level repeat, e.g. "(2 sc, inc) x 6". Its blocks are the
/// consecutive StitchBlocks in the round that share its id.
class RepeatGroup {
  String id;
  int repeatCount;

  RepeatGroup({required this.id, required this.repeatCount});
}

class StitchBlock {
  String id;
  StitchType stitchType;
  int repeatCount;
  int sequenceOrder;
  String? groupId; // null = not in a group

  StitchBlock({
    required this.id,
    required this.stitchType,
    required this.repeatCount,
    required this.sequenceOrder,
    this.groupId,
  });

  String get label => '${stitchType.abbreviation} x$repeatCount';
}

class PatternRound {
  String id;
  int roundNumber;
  String? joinType;
  List<StitchBlock> blocks; // whole round, in sequence order
  Map<String, RepeatGroup> groups; // keyed by group id

  PatternRound({
    required this.id,
    required this.roundNumber,
    this.joinType,
    required this.blocks,
    Map<String, RepeatGroup>? groups,
  }) : groups = groups ?? {};

  /// How many times this block is worked: its repeat x its group's repeat.
  int timesWorked(StitchBlock b) {
    final groupRepeat =
        b.groupId == null ? 1 : (groups[b.groupId]?.repeatCount ?? 1);
    return b.repeatCount * groupRepeat;
  }

  ({int consumed, int produced}) get counts {
    var consumed = 0;
    var produced = 0;
    for (final b in blocks) {
      final n = timesWorked(b);
      consumed += n * b.stitchType.consumes;
      produced += n * b.stitchType.produces;
    }
    return (consumed: consumed, produced: produced);
  }

  /// Stitches this round makes (fixes the old "6 inc shows 6 sts" bug).
  int get stitchCount => counts.produced;

  /// The round written out stitch by stitch, groups expanded.
  /// Used by the uneven-spacing warning (W2) in Step 5.
  List<StitchType> get expandedSequence {
    final out = <StitchType>[];
    var i = 0;
    while (i < blocks.length) {
      final gid = blocks[i].groupId;
      var j = i + 1;
      while (gid != null && j < blocks.length && blocks[j].groupId == gid) {
        j++;
      }
      final once = <StitchType>[
        for (final b in blocks.sublist(i, j))
          ...List.filled(b.repeatCount, b.stitchType),
      ];
      final reps = gid == null ? 1 : (groups[gid]?.repeatCount ?? 1);
      for (var k = 0; k < reps; k++) {
        out.addAll(once);
      }
      i = j;
    }
    return out;
  }
}

class CrochetPattern {
  String id;
  String name;
  double? hookSizeMm;
  String? yarnWeightCategory;
  List<PatternRound> rounds;

  CrochetPattern({
    required this.id,
    required this.name,
    this.hookSizeMm,
    this.yarnWeightCategory,
    required this.rounds,
  });
}