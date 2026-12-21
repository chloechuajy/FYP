// Importing a pattern someone pasted. The import-pattern function (Claude)
// copies the pattern out into rounds written the frogless way; this file
// reads that back, and checks every round with frogless's own parser and
// count checker, so nothing is taken on trust. Pure Dart, unit tested in
// test/pattern_import_test.dart.

import '../builder/round_check.dart';
import '../builder/round_text.dart';
import '../models/pattern_models.dart';

class ImportedRow {
  /// The pattern's own round numbers, e.g. 5 and 9 for "Rnds 5–9".
  final int from;
  final int to;

  /// The round in frogless notation, e.g. "(sc, inc) x6". Editable.
  String text;

  /// The total the pattern states for the round, if any.
  final int? count;

  /// Anything the notation can't hold ("change to pink", "BLO").
  final String? note;

  /// The reader wasn't sure what the round says.
  final bool unclear;

  ImportedRow({
    required this.from,
    required this.to,
    required this.text,
    this.count,
    this.note,
    this.unclear = false,
  });

  /// How many rounds this row stands for (at least 1).
  int get times => to >= from ? to - from + 1 : 1;

  String get label => times == 1 ? 'R$from' : 'R$from–R$to';

  factory ImportedRow.fromJson(Map<String, dynamic> j) {
    final from = (j['from'] as num?)?.toInt() ?? 1;
    final to = (j['to'] as num?)?.toInt() ?? from;
    final note = (j['note'] as String?)?.trim();
    return ImportedRow(
      from: from,
      to: to,
      text: (j['text'] as String? ?? '').trim(),
      count: (j['count'] as num?)?.toInt(),
      note: note == null || note.isEmpty ? null : note,
      unclear: j['unclear'] == true,
    );
  }
}

class ImportedPart {
  String name;
  final List<ImportedRow> rows;
  ImportedPart({required this.name, required this.rows});

  factory ImportedPart.fromJson(Map<String, dynamic> j) => ImportedPart(
    name: (j['name'] as String? ?? '').trim(),
    rows: [
      for (final r in (j['rounds'] as List? ?? const []))
        ImportedRow.fromJson(Map<String, dynamic>.from(r as Map)),
    ],
  );
}

class ImportedPattern {
  String title;
  double? hookMm;
  String? yarnWeight;
  final List<ImportedPart> parts;

  ImportedPattern({
    required this.title,
    this.hookMm,
    this.yarnWeight,
    required this.parts,
  });

  factory ImportedPattern.fromJson(Map<String, dynamic> j) {
    final yarn = j['yarn_weight'] as String?;
    return ImportedPattern(
      title: (j['title'] as String? ?? '').trim(),
      hookMm: (j['hook_mm'] as num?)?.toDouble(),
      yarnWeight: yarn == null || yarn == 'unknown' ? null : yarn,
      parts: [
        for (final p in (j['parts'] as List? ?? const []))
          ImportedPart.fromJson(Map<String, dynamic>.from(p as Map)),
      ]..removeWhere((p) => p.rows.isEmpty),
    );
  }
}

enum RowStatus {
  /// Reads cleanly and adds up.
  fine,

  /// Reads, but the count is off (or doesn't match what the pattern says).
  problem,

  /// Can't be read as stitches.
  unreadable,

  /// Can't be checked until a round above it can be read.
  waiting,
}

class RowReview {
  final RowStatus status;

  /// What to tell the person: the problem, or for a fine row its total.
  final String message;

  /// The round as read (null when unreadable).
  final ParsedRound? parsed;

  const RowReview(this.status, this.message, [this.parsed]);
}

/// Reads and checks every row of a part, in order. Each row is checked
/// against the round before it, exactly as the builder does.
List<RowReview> reviewRows(
  List<ImportedRow> rows,
  List<StitchType> types,
  String Function() newId,
) {
  final out = <RowReview>[];
  final rounds = <PatternRound>[]; // expanded, for the count check
  var blocked = false;

  for (final row in rows) {
    if (blocked) {
      out.add(
        const RowReview(
          RowStatus.waiting,
          'Checked once the round above can be read.',
        ),
      );
      continue;
    }
    ParsedRound parsed;
    try {
      parsed = parseRound(row.text, types, newId);
    } on RoundParseException catch (e) {
      out.add(RowReview(RowStatus.unreadable, e.message));
      blocked = true;
      continue;
    }

    final firstIndex = rounds.length;
    for (var k = 0; k < row.times; k++) {
      rounds.add(
        PatternRound(
          id: newId(),
          roundNumber: rounds.length + 1,
          blocks: parsed.blocks,
          groups: parsed.groups,
        ),
      );
    }
    final checks = checkRounds(rounds);
    final made = parsed.produced;

    // The first of this row's rounds that doesn't add up, if any.
    RoundCheck? bad;
    for (final c in checks.sublist(firstIndex)) {
      if (!c.isFine) {
        bad = c;
        break;
      }
    }
    if (bad != null) {
      final note = bad.note(active: false) ?? 'This round doesn\'t add up.';
      final where = row.times > 1
          ? 'R${row.from + bad.roundNumber - firstIndex - 1}: '
          : '';
      out.add(RowReview(RowStatus.problem, '$where$note', parsed));
    } else if (row.count != null && row.count != made) {
      out.add(
        RowReview(
          RowStatus.problem,
          'The pattern says ${row.count}, but this makes $made stitches.',
          parsed,
        ),
      );
    } else {
      out.add(RowReview(RowStatus.fine, '$made stitches', parsed));
    }
  }
  return out;
}

/// A part as a frogless pattern, rounds numbered from 1. Rows that can't be
/// read are left out, so check [reviewRows] first.
CrochetPattern partToPattern({
  required ImportedPart part,
  required String name,
  required double? hookMm,
  required String? yarnWeight,
  required List<StitchType> types,
  required String Function() newId,
}) {
  final rounds = <PatternRound>[];
  for (final row in part.rows) {
    final ParsedRound parsed;
    try {
      parsed = parseRound(row.text, types, newId);
    } on RoundParseException {
      continue;
    }
    final first = PatternRound(
      id: newId(),
      roundNumber: 0,
      blocks: parsed.blocks,
      groups: parsed.groups,
    );
    for (var k = 0; k < row.times; k++) {
      final round = k == 0 ? first : copyRoundWithNewIds(first, newId);
      round.roundNumber = rounds.length + 1;
      for (var b = 0; b < round.blocks.length; b++) {
        round.blocks[b].sequenceOrder = b;
      }
      rounds.add(round);
    }
  }
  return CrochetPattern(
    id: 'local-${newId()}',
    name: name,
    hookSizeMm: hookMm,
    yarnWeightCategory: yarnWeight,
    rounds: rounds,
  );
}
