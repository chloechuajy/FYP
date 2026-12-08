// Unit tests for the step builder's pure logic: typed rounds, per-round
// checks and quick fixes, and folding identical rounds.
// Run with: flutter test test/builder_test.dart

import 'package:flutter_test/flutter_test.dart';
import 'package:crochet_pattern_app/builder/round_check.dart';
import 'package:crochet_pattern_app/builder/round_runs.dart';
import 'package:crochet_pattern_app/builder/round_text.dart';
import 'package:crochet_pattern_app/models/pattern_models.dart';

const sc = StitchType(
  id: 'sc',
  abbreviation: 'sc',
  name: 'Single',
  consumes: 1,
  produces: 1,
);
const inc = StitchType(
  id: 'inc',
  abbreviation: 'inc',
  name: 'Increase',
  consumes: 1,
  produces: 2,
);
const dec = StitchType(
  id: 'dec',
  abbreviation: 'dec',
  name: 'Decrease',
  consumes: 2,
  produces: 1,
);
const hdc = StitchType(
  id: 'hdc',
  abbreviation: 'hdc',
  name: 'Half double',
  consumes: 1,
  produces: 1,
);
const dc = StitchType(
  id: 'dc',
  abbreviation: 'dc',
  name: 'Double',
  consumes: 1,
  produces: 1,
);
const slSt = StitchType(
  id: 'sl st',
  abbreviation: 'sl st',
  name: 'Slip',
  consumes: 1,
  produces: 1,
);
const ch = StitchType(
  id: 'ch',
  abbreviation: 'ch',
  name: 'Chain',
  consumes: 0,
  produces: 1,
);
const types = [sc, inc, dec, hdc, dc, slSt, ch];

var _n = 0;
String newId() => 'id${_n++}';

PatternRound typed(String text, [int number = 2]) {
  final p = parseRound(text, types, newId);
  return PatternRound(
    id: newId(),
    roundNumber: number,
    blocks: p.blocks,
    groups: p.groups,
  );
}

String roundTrip(String text) => writtenRound(typed(text));

void main() {
  group('parseRound reads the usual ways of writing a round', () {
    test('a count before the stitch', () => expect(roundTrip('6 sc'), '6 sc'));
    test(
      'a count after the stitch',
      () => expect(roundTrip('sc 3, inc'), '3 sc, inc'),
    );
    test('x after the stitch', () => expect(roundTrip('inc x6'), '6 inc'));
    test(
      'a repeat in round brackets',
      () => expect(roundTrip('(sc, inc) x6'), '(sc, inc) × 6'),
    );
    test('square brackets, × and *', () {
      expect(roundTrip('[2 sc, inc] × 6'), '(2 sc, inc) × 6');
      expect(roundTrip('(2 sc, inc)*6'), '(2 sc, inc) × 6');
    });
    test(
      'upper case and no spaces',
      () => expect(roundTrip('(2SC,INC)X6'), '(2 sc, inc) × 6'),
    );
    test(
      'neighbouring same stitches merge',
      () => expect(roundTrip('sc, sc, sc, inc'), '3 sc, inc'),
    );
    test('two-word and overlapping abbreviations', () {
      expect(roundTrip('5 hdc, dc, sl st'), '5 hdc, dc, sl st');
    });
    test('loose stitches around a repeat', () {
      expect(
        roundTrip('sc, (2 sc, inc) x5, 2 sc'),
        'sc, (2 sc, inc) × 5, 2 sc',
      );
    });
    test('counts come out right', () {
      final p = parseRound('(2 sc, inc) x6', types, newId);
      expect(p.consumed, 18);
      expect(p.produced, 24);
    });
    test('a matching stitch count at the end is accepted', () {
      expect(parseRound('(sc, inc) x6 (18)', types, newId).declaredCount, 18);
      expect(parseRound('6 dec [6 sts]', types, newId).declaredCount, 6);
    });
  });

  group('parseRound explains what is wrong', () {
    void fails(String text, String containing) {
      expect(
        () => parseRound(text, types, newId),
        throwsA(
          isA<RoundParseException>().having(
            (e) => e.message,
            'message',
            contains(containing),
          ),
        ),
      );
    }

    test('empty input', () => fails('  ', 'Type some stitches'));
    test('unknown stitch names the word and lists the stitches', () {
      fails('6 scc', '"scc" is not a stitch');
      fails('6 scc', 'sc, inc, dec');
    });
    test('repeat without times', () => fails('(sc, inc)', 'How many times'));
    test('unclosed bracket', () => fails('(sc, inc x6', 'not closed'));
    test(
      'stray closing bracket',
      () => fails('sc, inc) x6', 'no opening bracket'),
    );
    test(
      'nested repeats',
      () => fails('((sc, inc) x2, sc) x3', 'inside repeats'),
    );
    test('empty brackets', () => fails('() x6', 'empty'));
    test('number with no stitch', () => fails('6', 'no stitch after it'));
    test('wrong declared count names both numbers', () {
      fails('(sc, inc) x6 (20)', 'You wrote (20), but this makes 18');
    });
  });

  group('checkRounds', () {
    List<PatternRound> pattern(List<String> rows) => [
      for (var i = 0; i < rows.length; i++)
        rows[i].isEmpty
            ? PatternRound(id: newId(), roundNumber: i + 1, blocks: [])
            : typed(rows[i], i + 1),
    ];

    test('a correct sphere start', () {
      final c = checkRounds(pattern(['6 sc', '6 inc', '(sc, inc) x6']));
      expect(c.map((r) => r.state), [
        RoundState.ring,
        RoundState.ok,
        RoundState.ok,
      ]);
      expect(c[2].progress, 'All 12 stitches worked');
    });

    test(
      'short round: says how many are unworked and names the round before',
      () {
        final c = checkRounds(pattern(['6 sc', '6 inc', '(sc, inc) x5']))[2];
        expect(c.state, RoundState.short);
        expect(c.difference, 2);
        expect(
          c.note(active: false),
          contains('Works into 10 of the 12 stitches round 2 makes'),
        );
        expect(c.note(active: true), isNull); // the keypad already says it
        expect(c.isProblem(active: true), isFalse);
        expect(c.progress, '2 of 12 stitches left to work');
      },
    );

    test('over: always a problem, says how many to take off', () {
      final c = checkRounds(pattern(['6 sc', '6 inc', '14 sc']))[2];
      expect(c.state, RoundState.over);
      expect(c.note(active: true), contains('Take off 2'));
      expect(c.isProblem(active: true), isTrue);
    });

    test('points upstream when the round before is broken too', () {
      final c = checkRounds(pattern(['6 sc', '5 inc', '12 sc']));
      expect(c[1].state, RoundState.short);
      expect(c[2].previousHasProblem, isTrue);
      expect(c[2].note(active: false), contains('Round 2 has a problem too'));
    });

    test('empty round', () {
      final c = checkRounds(pattern(['6 sc', '']))[1];
      expect(c.state, RoundState.empty);
      expect(c.isProblem(active: false), isTrue);
    });
  });

  group('trimFromEnd', () {
    test('takes stitches off the loose end', () {
      final r = typed('(sc, inc) x6, 3 sc'); // uses 15
      expect(trimFromEnd(r, 2), [1, 1, 1]);
    });
    test('removes whole trailing blocks if needed', () {
      final r = typed('10 sc, 2 hdc'); // uses 12
      expect(trimFromEnd(r, 3), [9, 0]);
    });
    test('decreases use two each, so an odd excess may not land exactly', () {
      expect(trimFromEnd(typed('6 sc, 3 dec'), 1), isNull);
      expect(trimFromEnd(typed('6 sc, 3 dec'), 4), [6, 1]);
    });
    test('does not reach into a repeat', () {
      expect(trimFromEnd(typed('(sc, inc) x7'), 2), isNull);
    });
    test('chains are skipped, they use nothing', () {
      expect(trimFromEnd(typed('6 sc, ch'), 1), [5, 1]);
    });
    test('never empties the round', () {
      expect(trimFromEnd(typed('3 sc'), 3), isNull);
    });
  });

  group('runsOf folds identical correct rounds', () {
    final rounds = [
      typed('6 sc', 1),
      typed('6 inc', 2),
      typed('12 sc', 3),
      typed('12 sc', 4),
      typed('12 sc', 5),
      typed('6 dec', 6),
    ];
    final checks = checkRounds(rounds);

    test('three identical rounds become one run', () {
      expect(runsOf(rounds, checks, active: 5), [
        const RoundRun(0, 0),
        const RoundRun(1, 1),
        const RoundRun(2, 4),
        const RoundRun(5, 5),
      ]);
    });
    test('the active round is never folded', () {
      expect(runsOf(rounds, checks, active: 3), [
        const RoundRun(0, 0),
        const RoundRun(1, 1),
        const RoundRun(2, 2),
        const RoundRun(3, 3),
        const RoundRun(4, 4),
        const RoundRun(5, 5),
      ]);
    });
    test('a written line for the run', () {
      expect(writtenRunLine(rounds[2], rounds[4]), 'R3–R5: 12 sc (12)');
      expect(writtenLine(rounds[0]), 'R1: 6 sc in magic ring (6)');
    });
  });
}
