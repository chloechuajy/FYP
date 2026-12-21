// Hardcoded dummy data, used as a fallback until the real Supabase fetch
// succeeds (and for the very first app launch before any pattern is saved).

import '../models/pattern_models.dart';

const stSingle = StitchType(
  id: 'dummy-sc',
  abbreviation: 'sc',
  name: 'Single Crochet',
  consumes: 1,
  produces: 1,
  heightFactor: 1.0,
  yarnConsumptionFactor: 1.0,
);

const stIncrease = StitchType(
  id: 'dummy-inc',
  abbreviation: 'inc',
  name: 'Increase (2 sc in same st)',
  consumes: 1,
  produces: 2,
  heightFactor: 1.0,
  yarnConsumptionFactor: 1.9,
);

const stDecrease = StitchType(
  id: 'dummy-dec',
  abbreviation: 'dec',
  name: 'Decrease (sc2tog)',
  consumes: 2,
  produces: 1,
  heightFactor: 1.0,
  yarnConsumptionFactor: 1.6,
);

const List<StitchType> dummyStitchTypes = [stSingle, stIncrease, stDecrease];

/// A classic amigurumi sphere opening sequence: 6, 12, 18 stitches.
CrochetPattern buildDummyPattern() {
  return CrochetPattern(
    id: 'dummy-pattern-1',
    name: 'Amigurumi Sphere (sample)',
    hookSizeMm: 3.5,
    yarnWeightCategory: 'worsted',
    rounds: [
      PatternRound(
        id: 'r1',
        roundNumber: 1,
        joinType: 'spiral',
        blocks: [
          StitchBlock(id: 'b1', stitchType: stSingle, repeatCount: 6, sequenceOrder: 0),
        ],
      ),
      PatternRound(
        id: 'r2',
        roundNumber: 2,
        joinType: 'spiral',
        blocks: [
          StitchBlock(id: 'b2', stitchType: stIncrease, repeatCount: 6, sequenceOrder: 0),
        ],
      ),
      // (sc, inc) x 6
      PatternRound(
        id: 'r3',
        roundNumber: 3,
        joinType: 'spiral',
        groups: {'g1': RepeatGroup(id: 'g1', repeatCount: 6)},
        blocks: [
          StitchBlock(id: 'b3', stitchType: stSingle, repeatCount: 1, sequenceOrder: 0, groupId: 'g1'),
          StitchBlock(id: 'b4', stitchType: stIncrease, repeatCount: 1, sequenceOrder: 1, groupId: 'g1'),
        ],
      ),
    ],
  );
}

const snowmanProjectId = 'dummy-project-snowman';

/// Built-in 3-piece "Snowman" sample project (base sphere + 2 smaller spheres)
/// for testing multi-piece stacked cards and the Project view.
List<CrochetPattern> buildSnowmanPatterns() {
  return [
    // 1. Base sphere (6 -> 12 -> 18 -> 18 -> 12 -> 6)
    CrochetPattern(
      id: 'dummy-snowman-base',
      name: 'Snowman base (sphere)',
      hookSizeMm: 3.5,
      yarnWeightCategory: 'worsted',
      rounds: [
        PatternRound(
          id: 'sb-r1',
          roundNumber: 1,
          joinType: 'spiral',
          blocks: [
            StitchBlock(id: 'sb-b1', stitchType: stSingle, repeatCount: 6, sequenceOrder: 0),
          ],
        ),
        PatternRound(
          id: 'sb-r2',
          roundNumber: 2,
          joinType: 'spiral',
          blocks: [
            StitchBlock(id: 'sb-b2', stitchType: stIncrease, repeatCount: 6, sequenceOrder: 0),
          ],
        ),
        PatternRound(
          id: 'sb-r3',
          roundNumber: 3,
          joinType: 'spiral',
          groups: {'g1': RepeatGroup(id: 'g1', repeatCount: 6)},
          blocks: [
            StitchBlock(id: 'sb-b3', stitchType: stSingle, repeatCount: 1, sequenceOrder: 0, groupId: 'g1'),
            StitchBlock(id: 'sb-b4', stitchType: stIncrease, repeatCount: 1, sequenceOrder: 1, groupId: 'g1'),
          ],
        ),
        PatternRound(
          id: 'sb-r4',
          roundNumber: 4,
          joinType: 'spiral',
          blocks: [
            StitchBlock(id: 'sb-b5', stitchType: stSingle, repeatCount: 18, sequenceOrder: 0),
          ],
        ),
        PatternRound(
          id: 'sb-r5',
          roundNumber: 5,
          joinType: 'spiral',
          groups: {'g2': RepeatGroup(id: 'g2', repeatCount: 6)},
          blocks: [
            StitchBlock(id: 'sb-b6', stitchType: stSingle, repeatCount: 1, sequenceOrder: 0, groupId: 'g2'),
            StitchBlock(id: 'sb-b7', stitchType: stDecrease, repeatCount: 1, sequenceOrder: 1, groupId: 'g2'),
          ],
        ),
        PatternRound(
          id: 'sb-r6',
          roundNumber: 6,
          joinType: 'spiral',
          blocks: [
            StitchBlock(id: 'sb-b8', stitchType: stDecrease, repeatCount: 6, sequenceOrder: 0),
          ],
        ),
      ],
    ),
    // 2. Middle smaller sphere (6 -> 12 -> 12 -> 6)
    CrochetPattern(
      id: 'dummy-snowman-middle',
      name: 'Snowman middle',
      hookSizeMm: 3.5,
      yarnWeightCategory: 'worsted',
      rounds: [
        PatternRound(
          id: 'sm-r1',
          roundNumber: 1,
          joinType: 'spiral',
          blocks: [
            StitchBlock(id: 'sm-b1', stitchType: stSingle, repeatCount: 6, sequenceOrder: 0),
          ],
        ),
        PatternRound(
          id: 'sm-r2',
          roundNumber: 2,
          joinType: 'spiral',
          blocks: [
            StitchBlock(id: 'sm-b2', stitchType: stIncrease, repeatCount: 6, sequenceOrder: 0),
          ],
        ),
        PatternRound(
          id: 'sm-r3',
          roundNumber: 3,
          joinType: 'spiral',
          blocks: [
            StitchBlock(id: 'sm-b3', stitchType: stSingle, repeatCount: 12, sequenceOrder: 0),
          ],
        ),
        PatternRound(
          id: 'sm-r4',
          roundNumber: 4,
          joinType: 'spiral',
          blocks: [
            StitchBlock(id: 'sm-b4', stitchType: stDecrease, repeatCount: 6, sequenceOrder: 0),
          ],
        ),
      ],
    ),
    // 3. Head smaller sphere (6 -> 12 -> 6)
    CrochetPattern(
      id: 'dummy-snowman-head',
      name: 'Snowman head',
      hookSizeMm: 3.5,
      yarnWeightCategory: 'worsted',
      rounds: [
        PatternRound(
          id: 'sh-r1',
          roundNumber: 1,
          joinType: 'spiral',
          blocks: [
            StitchBlock(id: 'sh-b1', stitchType: stSingle, repeatCount: 6, sequenceOrder: 0),
          ],
        ),
        PatternRound(
          id: 'sh-r2',
          roundNumber: 2,
          joinType: 'spiral',
          blocks: [
            StitchBlock(id: 'sh-b2', stitchType: stIncrease, repeatCount: 6, sequenceOrder: 0),
          ],
        ),
        PatternRound(
          id: 'sh-r3',
          roundNumber: 3,
          joinType: 'spiral',
          blocks: [
            StitchBlock(id: 'sh-b3', stitchType: stDecrease, repeatCount: 6, sequenceOrder: 0),
          ],
        ),
      ],
    ),
  ];
}

CrochetPattern? findDummyPattern(String id) {
  if (id == 'dummy-pattern-1') return buildDummyPattern();
  for (final p in buildSnowmanPatterns()) {
    if (p.id == id) return p;
  }
  return null;
}

/// Editable base amigurumi shapes offered on the New tab.
enum StarterShape { sphere, oval, tube, cone, flatCircle, custom }

PatternRound _simpleRound(
  String id,
  int number,
  StitchType stitch,
  int count,
) {
  return PatternRound(
    id: id,
    roundNumber: number,
    joinType: 'spiral',
    blocks: [
      StitchBlock(
        id: '$id-b0',
        stitchType: stitch,
        repeatCount: count,
        sequenceOrder: 0,
      ),
    ],
  );
}

PatternRound _repeatRound(
  String id,
  int number,
  int repeats,
  int scBefore,
  StitchType action,
) {
  final groupId = '$id-g1';
  return PatternRound(
    id: id,
    roundNumber: number,
    joinType: 'spiral',
    groups: {groupId: RepeatGroup(id: groupId, repeatCount: repeats)},
    blocks: [
      StitchBlock(
        id: '$id-b0',
        stitchType: stSingle,
        repeatCount: scBefore,
        sequenceOrder: 0,
        groupId: groupId,
      ),
      StitchBlock(
        id: '$id-b1',
        stitchType: action,
        repeatCount: 1,
        sequenceOrder: 1,
        groupId: groupId,
      ),
    ],
  );
}

/// Builds a ready-to-edit starter pattern for each base shape.
CrochetPattern buildStarterShapePattern(StarterShape shape) {
  return switch (shape) {
    StarterShape.sphere => CrochetPattern(
      id: 'starter-sphere',
      name: 'Sphere',
      hookSizeMm: 3.5,
      yarnWeightCategory: 'worsted',
      rounds: [
        _simpleRound('sp-r1', 1, stSingle, 6),
        _simpleRound('sp-r2', 2, stIncrease, 6),
        _repeatRound('sp-r3', 3, 6, 1, stIncrease),
        _simpleRound('sp-r4', 4, stSingle, 18),
        _repeatRound('sp-r5', 5, 6, 1, stDecrease),
        _simpleRound('sp-r6', 6, stDecrease, 6),
      ],
    ),
    StarterShape.oval => CrochetPattern(
      id: 'starter-oval',
      name: 'Oval',
      hookSizeMm: 3.5,
      yarnWeightCategory: 'worsted',
      rounds: [
        _simpleRound('ov-r1', 1, stSingle, 6),
        _simpleRound('ov-r2', 2, stIncrease, 6),
        _repeatRound('ov-r3', 3, 6, 1, stIncrease),
        _simpleRound('ov-r4', 4, stSingle, 18),
        _simpleRound('ov-r5', 5, stSingle, 18),
        _simpleRound('ov-r6', 6, stSingle, 18),
        _repeatRound('ov-r7', 7, 6, 1, stDecrease),
        _simpleRound('ov-r8', 8, stDecrease, 6),
      ],
    ),
    StarterShape.tube => CrochetPattern(
      id: 'starter-tube',
      name: 'Tube',
      hookSizeMm: 3.5,
      yarnWeightCategory: 'worsted',
      rounds: [
        _simpleRound('tb-r1', 1, stSingle, 6),
        _simpleRound('tb-r2', 2, stIncrease, 6),
        _simpleRound('tb-r3', 3, stSingle, 12),
        _simpleRound('tb-r4', 4, stSingle, 12),
        _simpleRound('tb-r5', 5, stSingle, 12),
        _simpleRound('tb-r6', 6, stSingle, 12),
      ],
    ),
    StarterShape.cone => CrochetPattern(
      id: 'starter-cone',
      name: 'Cone',
      hookSizeMm: 3.5,
      yarnWeightCategory: 'worsted',
      rounds: [
        _simpleRound('cn-r1', 1, stSingle, 6),
        _simpleRound('cn-r2', 2, stSingle, 6),
        _repeatRound('cn-r3', 3, 3, 1, stIncrease),
        _simpleRound('cn-r4', 4, stSingle, 9),
        _repeatRound('cn-r5', 5, 3, 2, stIncrease),
        _simpleRound('cn-r6', 6, stSingle, 12),
      ],
    ),
    StarterShape.flatCircle => CrochetPattern(
      id: 'starter-circle',
      name: 'Flat circle',
      hookSizeMm: 3.5,
      yarnWeightCategory: 'worsted',
      rounds: [
        _simpleRound('fc-r1', 1, stSingle, 6),
        _simpleRound('fc-r2', 2, stIncrease, 6),
        _repeatRound('fc-r3', 3, 6, 1, stIncrease),
        _repeatRound('fc-r4', 4, 6, 2, stIncrease),
      ],
    ),
    StarterShape.custom => CrochetPattern(
      id: 'starter-custom',
      name: 'Custom piece',
      hookSizeMm: 3.5,
      yarnWeightCategory: 'worsted',
      rounds: [
        _simpleRound('cu-r1', 1, stSingle, 6),
      ],
    ),
  };
}
