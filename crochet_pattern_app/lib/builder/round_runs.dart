// Folds runs of identical rounds ("Rounds 5–9: 30 sc") so long amigurumi
// patterns stay short on screen. Pure Dart, tested in test/round_runs_test.dart.

import '../models/pattern_models.dart';
import 'round_check.dart';
import 'round_text.dart';

/// Rounds [first]..[last] (indexes, inclusive). A single round has first == last.
class RoundRun {
  final int first;
  final int last;
  const RoundRun(this.first, this.last);

  int get length => last - first + 1;
  bool get isFolded => length > 1;

  @override
  bool operator ==(Object other) => other is RoundRun && other.first == first && other.last == last;
  @override
  int get hashCode => Object.hash(first, last);
  @override
  String toString() => 'RoundRun($first, $last)';
}

/// Groups consecutive rounds that read the same and are all correct.
/// Round 1 (the magic ring) and the [active] round are never folded, so the
/// round you are editing is always shown on its own.
List<RoundRun> runsOf(List<PatternRound> rounds, List<RoundCheck> checks, {required int active}) {
  final out = <RoundRun>[];
  var i = 0;
  while (i < rounds.length) {
    var j = i;
    bool foldable(int k) => k != 0 && k != active && checks[k].state == RoundState.ok;
    if (foldable(i)) {
      final text = writtenRound(rounds[i]);
      while (j + 1 < rounds.length && foldable(j + 1) && writtenRound(rounds[j + 1]) == text) {
        j++;
      }
    }
    out.add(RoundRun(i, j));
    i = j + 1;
  }
  return out;
}
