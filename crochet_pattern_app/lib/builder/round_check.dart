// What the builder says about each round while you edit it: is the stitch
// count right, and if not, why and what would fix it. Pure Dart, unit tested
// in test/round_check_test.dart. (The calculator's V1–V7 rules still decide
// whether the whole pattern is valid; this is the friendly, per-round view.)

import '../models/pattern_models.dart';

enum RoundState {
  /// Round 1: works into the magic ring, any count is fine.
  ring,

  /// Works into exactly the stitches the round before made.
  ok,

  /// No stitches yet.
  empty,

  /// Leaves some of the previous round's stitches unworked.
  short,

  /// Works into more stitches than the previous round made.
  over,
}

class RoundCheck {
  final RoundState state;
  final int roundNumber;
  final int? previous; // stitches the round before made (null for round 1)
  final int used; // stitches this round works into
  final int made; // stitches this round makes

  /// True when the round before has a problem of its own, so fixing that
  /// one first may fix this one too.
  final bool previousHasProblem;

  const RoundCheck({
    required this.state,
    required this.roundNumber,
    required this.previous,
    required this.used,
    required this.made,
    this.previousHasProblem = false,
  });

  /// Stitches still to work (short), or worked too many (over).
  int get difference => previous == null ? 0 : (previous! - used).abs();

  bool get isFine => state == RoundState.ok || state == RoundState.ring;

  /// The status line under the active round, e.g. "3 of 18 stitches left to work".
  String get progress {
    final p = previous;
    if (p == null) return '$made stitches in the magic ring';
    switch (state) {
      case RoundState.over:
        return '$difference too many: round ${roundNumber - 1} makes $p';
      case RoundState.ok:
        return 'All $p stitches worked';
      default:
        return '$difference of $p stitches left to work';
    }
  }

  /// A note for the round, or null when there is nothing to say.
  /// [active] is the round being edited, where an unfinished round is normal.
  String? note({required bool active}) {
    final p = previous;
    final before = 'round ${roundNumber - 1}';
    final upstream = previousHasProblem
        ? ' Round ${roundNumber - 1} has a problem too: fixing it first may fix this.'
        : '';
    switch (state) {
      case RoundState.ring:
      case RoundState.ok:
        return null;
      case RoundState.empty:
        return active ? 'Tap stitches below, or type the round.' : 'Empty. Add stitches, or delete this round.';
      case RoundState.short:
        if (active) return null; // the keypad shows "n left to work"
        return 'Works into $used of the $p stitches $before makes, so $difference '
            '${difference == 1 ? 'is' : 'are'} left unworked. Add $difference more, '
            'or make $before smaller.$upstream';
      case RoundState.over:
        return 'Works into $used stitches, but $before only makes $p. Take off $difference, '
            'or make $before bigger.$upstream';
    }
  }

  /// Whether the note should be shown as an error (red) rather than a hint.
  bool isProblem({required bool active}) {
    switch (state) {
      case RoundState.over:
        return true;
      case RoundState.empty:
      case RoundState.short:
        return !active;
      default:
        return false;
    }
  }
}

/// Checks every round against the one before it.
List<RoundCheck> checkRounds(List<PatternRound> rounds) {
  final out = <RoundCheck>[];
  for (var i = 0; i < rounds.length; i++) {
    final round = rounds[i];
    final c = round.counts;
    final prev = i == 0 ? null : rounds[i - 1].stitchCount;
    RoundState state;
    if (round.blocks.isEmpty) {
      state = RoundState.empty;
    } else if (prev == null) {
      state = RoundState.ring;
    } else if (c.consumed < prev) {
      state = RoundState.short;
    } else if (c.consumed > prev) {
      state = RoundState.over;
    } else {
      state = RoundState.ok;
    }
    out.add(
      RoundCheck(
        state: state,
        roundNumber: i + 1,
        previous: prev,
        used: c.consumed,
        made: c.produced,
        previousHasProblem: i > 0 && !out[i - 1].isFine,
      ),
    );
  }
  return out;
}

/// For a round that works into [excess] too many stitches: new repeat counts
/// for its blocks (0 = remove the block) that take stitches off the loose
/// stitches at the end until it fits exactly. Null if that isn't possible
/// (the extra stitches are inside a repeat, or the counts don't land exactly).
List<int>? trimFromEnd(PatternRound round, int excess) {
  if (excess <= 0) return null;
  final counts = [for (final b in round.blocks) b.repeatCount];
  var left = excess;
  for (var k = round.blocks.length - 1; k >= 0 && left > 0; k--) {
    final b = round.blocks[k];
    if (b.groupId != null) break; // don't reach into a repeat
    final uses = b.stitchType.consumes;
    if (uses == 0) continue; // chains use nothing: removing them doesn't help
    while (counts[k] > 0 && left > 0) {
      counts[k]--;
      left -= uses;
    }
  }
  if (left != 0) return null;
  if (counts.every((c) => c == 0)) return null; // would empty the round
  return counts;
}
