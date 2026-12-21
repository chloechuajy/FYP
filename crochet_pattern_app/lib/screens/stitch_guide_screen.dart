// Stitch Library: simple, instant pocket cheat-sheet synced with the app's
// US/UK crochet terms preference. No animations, no search bar, no extra
// right-side counts — tap any row to read its plain-English steps.

import 'package:flutter/material.dart';

import '../data/app_settings.dart';
import '../theme.dart';
import '../widgets/brand/paper_background.dart';

enum _BadgeTone { plain, increase, decrease, technique, shorthand }

class _StitchEntry {
  final String id;
  final String usAbbr;
  final String ukAbbr;
  final String usName;
  final String ukName;
  final String how;
  final _BadgeTone tone;
  final (int uses, int makes)? count;

  const _StitchEntry({
    required this.id,
    required this.usAbbr,
    String? ukAbbr,
    required this.usName,
    String? ukName,
    required this.how,
    required this.tone,
    this.count,
  }) : ukAbbr = ukAbbr ?? usAbbr,
       ukName = ukName ?? usName;

  bool get differsInUk => usAbbr != ukAbbr || usName != ukName;
}

const _stitchEntries = <_StitchEntry>[
  _StitchEntry(
    id: 'sc',
    usAbbr: 'sc',
    ukAbbr: 'dc',
    usName: 'Single crochet',
    ukName: 'Double crochet',
    how:
        'Insert the hook, yarn over and pull up a loop, then yarn over and pull through both loops. The main amigurumi stitch.',
    tone: _BadgeTone.plain,
    count: (1, 1),
  ),
  _StitchEntry(
    id: 'hdc',
    usAbbr: 'hdc',
    ukAbbr: 'htr',
    usName: 'Half double crochet',
    ukName: 'Half treble crochet',
    how:
        'Yarn over, insert, pull up a loop, then yarn over and pull through all three loops.',
    tone: _BadgeTone.plain,
    count: (1, 1),
  ),
  _StitchEntry(
    id: 'dc',
    usAbbr: 'dc',
    ukAbbr: 'tr',
    usName: 'Double crochet',
    ukName: 'Treble crochet',
    how:
        'Yarn over, insert, pull up a loop, then yarn over and pull through two loops, twice.',
    tone: _BadgeTone.plain,
    count: (1, 1),
  ),
  _StitchEntry(
    id: 'ch',
    usAbbr: 'ch',
    usName: 'Chain',
    how: 'Yarn over and pull through the loop on your hook.',
    tone: _BadgeTone.plain,
    count: (0, 1),
  ),
  _StitchEntry(
    id: 'slst',
    usAbbr: 'sl st',
    ukAbbr: 'ss',
    usName: 'Slip stitch',
    how:
        'Insert the hook, yarn over and pull straight through both the stitch and the loop on your hook. Used to join and finish.',
    tone: _BadgeTone.plain,
    count: (0, 0),
  ),
  _StitchEntry(
    id: 'inc',
    usAbbr: 'inc',
    usName: 'Increase',
    how: 'Two single crochets in the same stitch. Makes the round grow wider.',
    tone: _BadgeTone.increase,
    count: (1, 2),
  ),
  _StitchEntry(
    id: 'dec',
    usAbbr: 'dec',
    ukAbbr: 'dc2tog',
    usName: 'Decrease',
    how:
        'Single crochet two stitches together (sc2tog): pull up a loop in each of the next two stitches, then yarn over and pull through all three.',
    tone: _BadgeTone.decrease,
    count: (2, 1),
  ),
  _StitchEntry(
    id: 'invdec',
    usAbbr: 'inv dec',
    usName: 'Invisible decrease',
    how:
        'Insert into the front loops of the next two stitches, pull up a loop through both, then yarn over and pull through two. Neater on amigurumi.',
    tone: _BadgeTone.decrease,
    count: (2, 1),
  ),
  _StitchEntry(
    id: 'mr',
    usAbbr: 'MR',
    usName: 'Magic ring',
    how:
        'An adjustable loop you work Round 1 into, then pull tight so there is no hole in the middle.',
    tone: _BadgeTone.technique,
  ),
  _StitchEntry(
    id: 'flo',
    usAbbr: 'FLO',
    usName: 'Front loop only',
    how: 'Work into the loop nearest you. Leaves a neat ridge on the back.',
    tone: _BadgeTone.technique,
  ),
  _StitchEntry(
    id: 'blo',
    usAbbr: 'BLO',
    usName: 'Back loop only',
    how:
        'Work into the loop furthest from you. Leaves a ridge on the front, often used for flat bases.',
    tone: _BadgeTone.technique,
  ),
];

const _shorthandEntries = <_StitchEntry>[
  _StitchEntry(
    id: 'rep',
    usAbbr: '(…) × 6',
    usName: 'Repeat',
    how:
        'Do everything inside the brackets, then repeat it until you have done it 6 times in all. (sc, inc) × 6 makes 18 stitches.',
    tone: _BadgeTone.shorthand,
  ),
  _StitchEntry(
    id: 'total',
    usAbbr: '[18]',
    usName: 'Round total',
    how:
        'The number at the end of a round is how many stitches you should have once it is done. Frogless checks this for you.',
    tone: _BadgeTone.shorthand,
  ),
  _StitchEntry(
    id: 'rnd',
    usAbbr: 'Rnd',
    usName: 'Round',
    how:
        'Amigurumi is usually worked in a spiral, so rounds are not joined. A stitch marker shows where each one starts.',
    tone: _BadgeTone.shorthand,
  ),
  _StitchEntry(
    id: 'sts',
    usAbbr: 'st / sts',
    usName: 'Stitch, stitches',
    how:
        '"sc in each st around" means one single crochet in every stitch of the round.',
    tone: _BadgeTone.shorthand,
  ),
];

class StitchGuideScreen extends StatefulWidget {
  const StitchGuideScreen({super.key});

  @override
  State<StitchGuideScreen> createState() => _StitchGuideScreenState();
}

class _StitchGuideScreenState extends State<StitchGuideScreen> {
  String? _expandedId = 'inc';

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: AppSettings.useUkTerms,
      builder: (context, ukTerms, _) {
        return Scaffold(
          body: PaperBackground(
            child: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 10, 20, 4),
                        child: SizedBox(
                          height: 46,
                          child: Row(
                            children: [
                              IconButton(
                                tooltip: 'Back',
                                onPressed: () =>
                                    Navigator.of(context).maybePop(),
                                icon: const Icon(
                                  Icons.arrow_back_rounded,
                                  color: Pond.darkGreen,
                                ),
                              ),
                              const Expanded(
                                child: Text(
                                  'Stitch Library',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: bodyFont,
                                    fontSize: 21,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.4,
                                    color: Pond.darkGreen,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(20, 10, 20, 40),
                          children: [
                            _TermsToggle(
                              ukTerms: ukTerms,
                              onChanged: AppSettings.setUkTerms,
                            ),
                            const SizedBox(height: 18),
                            _CheatSheetCard(
                              entries: _stitchEntries,
                              ukTerms: ukTerms,
                              expandedId: _expandedId,
                              onToggle: (id) => setState(
                                () => _expandedId =
                                    _expandedId == id ? null : id,
                              ),
                            ),
                            const SizedBox(height: 24),
                            Padding(
                              padding: const EdgeInsets.only(
                                left: 4,
                                bottom: 10,
                              ),
                              child: Text(
                                'Reading a pattern',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.3,
                                  color: Pond.darkGreen.withValues(alpha: 0.6),
                                ),
                              ),
                            ),
                            _CheatSheetCard(
                              entries: _shorthandEntries,
                              ukTerms: ukTerms,
                              expandedId: _expandedId,
                              onToggle: (id) => setState(
                                () => _expandedId =
                                    _expandedId == id ? null : id,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _TermsToggle extends StatelessWidget {
  final bool ukTerms;
  final ValueChanged<bool> onChanged;

  const _TermsToggle({required this.ukTerms, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: cardEdge, width: 1.5),
      ),
      child: Row(
        children: [
          Expanded(
            child: _SegmentButton(
              label: 'US terms',
              selected: !ukTerms,
              onTap: () => onChanged(false),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _SegmentButton(
              label: 'UK terms',
              selected: ukTerms,
              onTap: () => onChanged(true),
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SegmentButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: selected ? Pond.darkGreen : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
            color: selected
                ? Pond.beige
                : Pond.darkGreen.withValues(alpha: 0.6),
          ),
        ),
      ),
    );
  }
}

class _CheatSheetCard extends StatelessWidget {
  final List<_StitchEntry> entries;
  final bool ukTerms;
  final String? expandedId;
  final ValueChanged<String> onToggle;

  const _CheatSheetCard({
    required this.entries,
    required this.ukTerms,
    required this.expandedId,
    required this.onToggle,
  });

  ({Color bg, Color fg}) _badgeColors(_BadgeTone tone) {
    return switch (tone) {
      _BadgeTone.increase => (bg: AppColors.mossSoft, fg: AppColors.moss),
      _BadgeTone.decrease => (bg: AppColors.roseSoft, fg: AppColors.rose),
      _BadgeTone.technique => (bg: Pond.beige, fg: Pond.darkGreen),
      _BadgeTone.shorthand => (
        bg: Pond.teal.withValues(alpha: 0.12),
        fg: Pond.teal,
      ),
      _BadgeTone.plain => (bg: AppColors.plainSoft, fg: AppColors.ink),
    };
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: cardEdge, width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (final (i, entry) in entries.indexed) ...[
            if (i > 0)
              Divider(
                height: 1,
                thickness: 1,
                color: Pond.darkGreen.withValues(alpha: 0.08),
              ),
            _StitchRow(
              entry: entry,
              ukTerms: ukTerms,
              expanded: expandedId == entry.id,
              colors: _badgeColors(entry.tone),
              onTap: () => onToggle(entry.id),
            ),
          ],
        ],
      ),
    );
  }
}

class _StitchRow extends StatelessWidget {
  final _StitchEntry entry;
  final bool ukTerms;
  final bool expanded;
  final ({Color bg, Color fg}) colors;
  final VoidCallback onTap;

  const _StitchRow({
    required this.entry,
    required this.ukTerms,
    required this.expanded,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final abbr = ukTerms ? entry.ukAbbr : entry.usAbbr;
    final name = ukTerms ? entry.ukName : entry.usName;
    final altTag = entry.differsInUk
        ? (ukTerms ? 'US ${entry.usAbbr}' : 'UK ${entry.ukAbbr}')
        : null;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  constraints: const BoxConstraints(minWidth: 58),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: colors.bg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    abbr,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: colors.fg,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: Pond.darkGreen,
                        ),
                      ),
                      if (altTag != null)
                        Text(
                          altTag,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Pond.darkGreen.withValues(alpha: 0.48),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  expanded
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  size: 20,
                  color: Pond.darkGreen.withValues(alpha: 0.42),
                ),
              ],
            ),
            if (expanded)
              Padding(
                padding: const EdgeInsets.only(left: 70, top: 8, right: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      noOrphan(entry.how),
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.42,
                        fontWeight: FontWeight.w600,
                        color: Pond.darkGreen.withValues(alpha: 0.72),
                      ),
                    ),
                    if (entry.count != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Uses ${entry.count!.$1} from round below → makes ${entry.count!.$2}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Pond.teal.withValues(alpha: 0.85),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
