// Rounds as text: writing a round the way a crocheter would ("(2 sc, inc) × 6")
// and reading a typed round back into blocks and repeat groups.
// No Flutter here, so all of it is unit tested (test/round_text_test.dart).

import '../models/pattern_models.dart';

/// A piece of a round: one loose block, or a whole repeat group.
class RoundPiece {
  final String? groupId;
  final List<StitchBlock> blocks;
  RoundPiece(this.groupId, this.blocks);

  bool get isRepeat => groupId != null;
}

List<RoundPiece> piecesOf(PatternRound round) {
  final out = <RoundPiece>[];
  for (final b in round.blocks) {
    final gid = b.groupId;
    if (gid != null && out.isNotEmpty && out.last.groupId == gid) {
      out.last.blocks.add(b);
    } else {
      out.add(RoundPiece(gid, [b]));
    }
  }
  return out;
}

String _blockText(StitchBlock b) =>
    b.repeatCount == 1 ? b.stitchType.abbreviation : '${b.repeatCount} ${b.stitchType.abbreviation}';

String pieceText(PatternRound round, RoundPiece piece) {
  if (!piece.isRepeat) return _blockText(piece.blocks.single);
  final times = round.groups[piece.groupId]?.repeatCount ?? 1;
  return '(${piece.blocks.map(_blockText).join(', ')}) × $times';
}

/// The round as a crocheter would write it, e.g. "(2 sc, inc) × 6".
String writtenRound(PatternRound round) => piecesOf(round).map((p) => pieceText(round, p)).join(', ');

/// One line of the written pattern, e.g. "R3: (sc, inc) × 6 (18)".
String writtenLine(PatternRound round) {
  final body = round.blocks.isEmpty ? '(empty)' : writtenRound(round);
  final ring = round.roundNumber == 1 ? ' in magic ring' : '';
  return 'R${round.roundNumber}: $body$ring (${round.stitchCount})';
}

/// The same text for a run of identical rounds, e.g. "R5–R9: 30 sc (30)".
String writtenRunLine(PatternRound first, PatternRound last) {
  if (identical(first, last)) return writtenLine(first);
  return 'R${first.roundNumber}–R${last.roundNumber}: ${writtenRound(first)} (${first.stitchCount})';
}

/// A deep copy with the same ids (for Undo).
PatternRound copyRound(PatternRound r) => PatternRound(
  id: r.id,
  roundNumber: r.roundNumber,
  joinType: r.joinType,
  blocks: [
    for (final b in r.blocks)
      StitchBlock(
        id: b.id,
        stitchType: b.stitchType,
        repeatCount: b.repeatCount,
        sequenceOrder: b.sequenceOrder,
        groupId: b.groupId,
      ),
  ],
  groups: {for (final g in r.groups.values) g.id: RepeatGroup(id: g.id, repeatCount: g.repeatCount)},
);

/// A deep copy with fresh ids (for Duplicate).
PatternRound copyRoundWithNewIds(PatternRound source, String Function() newId) {
  final groupIds = <String, String>{};
  final copy = PatternRound(id: newId(), roundNumber: 0, joinType: source.joinType, blocks: []);
  for (final g in source.groups.values) {
    final id = newId();
    groupIds[g.id] = id;
    copy.groups[id] = RepeatGroup(id: id, repeatCount: g.repeatCount);
  }
  for (final b in source.blocks) {
    copy.blocks.add(
      StitchBlock(
        id: newId(),
        stitchType: b.stitchType,
        repeatCount: b.repeatCount,
        sequenceOrder: 0,
        groupId: b.groupId == null ? null : groupIds[b.groupId],
      ),
    );
  }
  return copy;
}

// ---------------------------------------------------------------- parsing

/// A typed round that can't be read. [message] is written for the user.
class RoundParseException implements Exception {
  final String message;
  RoundParseException(this.message);
  @override
  String toString() => message;
}

class ParsedRound {
  final List<StitchBlock> blocks;
  final Map<String, RepeatGroup> groups;

  /// A count written at the end, e.g. the 18 in "(sc, inc) x6 (18)".
  final int? declaredCount;

  ParsedRound(this.blocks, this.groups, this.declaredCount);

  int get produced => PatternRound(id: '', roundNumber: 0, blocks: blocks, groups: groups).stitchCount;
  int get consumed => PatternRound(id: '', roundNumber: 0, blocks: blocks, groups: groups).counts.consumed;
}

/// Reads a round typed the usual way. Accepts, for example:
///   6 sc          sc, inc       (sc, inc) x6        [2 sc, inc] × 6
///   inc x6        sc 3, inc     (2 sc, inc) *6 (24)  sl st
/// Stitches next to each other merge ("sc, sc" is "2 sc"). A number in
/// brackets on its own at the end is the stitch count, and must match.
ParsedRound parseRound(String input, List<StitchType> types, String Function() newId) {
  final s = input.toLowerCase().replaceAll('×', 'x').replaceAll('*', 'x').trim();
  if (s.isEmpty) throw RoundParseException('Type some stitches, e.g. (sc, inc) x6.');

  // Longest first, so "sl st" wins over "sl" and "hdc" over "dc".
  final byLength = [...types]..sort((a, b) => b.abbreviation.length.compareTo(a.abbreviation.length));
  final known = types.map((t) => t.abbreviation).join(', ');

  final blocks = <StitchBlock>[];
  final groups = <String, RepeatGroup>{};
  int? declared;
  String? openGroup; // id of the group being read
  var openGroupHasStitches = false;
  int? pendingCount; // a number waiting for its stitch, as in "6 sc"
  StitchBlock? lastBlock; // for "sc x6" and "sc 3"
  var i = 0;

  bool isLetter(int at) => at < s.length && RegExp(r'[a-z]').hasMatch(s[at]);

  int readNumber() {
    final start = i;
    while (i < s.length && RegExp(r'\d').hasMatch(s[i])) {
      i++;
    }
    return int.parse(s.substring(start, i));
  }

  void skipSpaces() {
    while (i < s.length && s[i] == ' ') {
      i++;
    }
  }

  /// "x6" / "x 6" after a stitch or a closing bracket. Returns null if absent.
  int? readTimes() {
    final save = i;
    skipSpaces();
    if (i < s.length && s[i] == 'x' && !isLetter(i + 1)) {
      i++;
      skipSpaces();
      if (i < s.length && RegExp(r'\d').hasMatch(s[i])) return readNumber();
      throw RoundParseException('"x" needs a number after it, e.g. x6.');
    }
    i = save;
    return null;
  }

  void addStitch(StitchType t, int count) {
    if (count < 1) throw RoundParseException('Stitch counts start at 1 (found 0 ${t.abbreviation}).');
    final prev = blocks.isEmpty ? null : blocks.last;
    if (prev != null && prev.groupId == openGroup && prev.stitchType.id == t.id) {
      prev.repeatCount += count;
      lastBlock = prev;
    } else {
      lastBlock = StitchBlock(
        id: newId(),
        stitchType: t,
        repeatCount: count,
        sequenceOrder: blocks.length,
        groupId: openGroup,
      );
      blocks.add(lastBlock!);
    }
    if (openGroup != null) openGroupHasStitches = true;
  }

  while (i < s.length) {
    final c = s[i];
    if (c == ' ' || c == ',' || c == ';' || c == '.') {
      i++;
      continue;
    }

    if (RegExp(r'\d').hasMatch(c)) {
      final n = readNumber();
      // "sc 3": a number straight after a stitch, with no stitch after it, counts that stitch.
      skipSpaces();
      final nextIsStitch = i < s.length && isLetter(i) && !(s[i] == 'x' && !isLetter(i + 1));
      if (!nextIsStitch && lastBlock != null && pendingCount == null) {
        lastBlock!.repeatCount += n - 1;
        lastBlock = null;
        continue;
      }
      if (pendingCount != null) {
        throw RoundParseException('Two numbers in a row ($pendingCount $n). Which one is the count?');
      }
      pendingCount = n;
      continue;
    }

    if (c == '(' || c == '[') {
      if (pendingCount != null) {
        throw RoundParseException('Put the repeat count after the brackets, e.g. (sc, inc) x$pendingCount.');
      }
      final close = c == '(' ? ')' : ']';
      // "(18)" on its own at the end: the stitch count.
      final m = RegExp('^\\$c\\s*(\\d+)\\s*(?:sts?|stitches)?\\s*\\$close\\s*\$').firstMatch(s.substring(i));
      if (m != null && blocks.isNotEmpty && openGroup == null) {
        declared = int.parse(m.group(1)!);
        i = s.length;
        continue;
      }
      if (openGroup != null) {
        throw RoundParseException('Repeats inside repeats are not supported yet. Write the inner part out.');
      }
      openGroup = newId();
      openGroupHasStitches = false;
      lastBlock = null;
      i++;
      continue;
    }

    if (c == ')' || c == ']') {
      final gid = openGroup;
      if (gid == null) throw RoundParseException('There is a closing "$c" with no opening bracket.');
      if (pendingCount != null) {
        throw RoundParseException('"$pendingCount" inside the brackets has no stitch after it.');
      }
      if (!openGroupHasStitches) throw RoundParseException('The brackets are empty.');
      i++;
      final times = readTimes();
      if (times == null) {
        throw RoundParseException('How many times is the repeat worked? Add it after the bracket, e.g. ) x6.');
      }
      if (times < 1) throw RoundParseException('A repeat is worked at least once (found x0).');
      groups[gid] = RepeatGroup(id: gid, repeatCount: times);
      openGroup = null;
      lastBlock = null;
      continue;
    }

    // A stitch abbreviation.
    StitchType? match;
    for (final t in byLength) {
      final a = t.abbreviation.toLowerCase();
      if (s.startsWith(a, i) && !isLetter(i + a.length)) {
        match = t;
        break;
      }
    }
    if (match == null) {
      final word = RegExp(r'[a-z]+').matchAsPrefix(s, i)?.group(0) ?? c;
      throw RoundParseException('"$word" is not a stitch I know. Try: $known.');
    }
    i += match.abbreviation.length;
    final count = pendingCount ?? 1;
    pendingCount = null;
    addStitch(match, count);
    final times = readTimes();
    if (times != null) {
      if (times < 1) throw RoundParseException('A count starts at 1 (found x0).');
      lastBlock!.repeatCount += count * (times - 1);
      lastBlock = null;
    }
  }

  if (openGroup != null) throw RoundParseException('A bracket was opened but not closed.');
  if (pendingCount != null) throw RoundParseException('"$pendingCount" at the end has no stitch after it.');
  if (blocks.isEmpty) throw RoundParseException('No stitches found. Try something like 6 sc.');

  for (var k = 0; k < blocks.length; k++) {
    blocks[k].sequenceOrder = k;
  }
  final parsed = ParsedRound(blocks, groups, declared);
  if (declared != null && declared != parsed.produced) {
    throw RoundParseException('You wrote ($declared), but this makes ${parsed.produced} stitches.');
  }
  return parsed;
}
