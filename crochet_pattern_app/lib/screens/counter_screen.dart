// "Counter", the middle tab (Variation 3A): prominent project switcher bar,
// piece pills, smooth animated progress ring, bold dark-green stitch + total
// count spotlight bar, and full interactive pattern rounds list below.

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../builder/round_text.dart';
import '../data/app_settings.dart';
import '../data/dummy_data.dart';
import '../data/pattern_repository.dart';
import '../data/project_store.dart';
import '../models/pattern_models.dart';
import '../theme.dart';
import '../widgets/brand/motion.dart';
import '../widgets/brand/tab_page_header.dart';

const _counterRoundPrefix = 'frogless_counter_round_';

class CounterScreen extends StatefulWidget {
  final Future<List<PatternSummary>> Function()? loadPatterns;
  final Listenable? changes;

  const CounterScreen({super.key, this.loadPatterns, this.changes});

  @override
  State<CounterScreen> createState() => _CounterScreenState();
}

sealed class _CounterTarget {
  String get id;
  String get label;
  const _CounterTarget();
}

class _ProjectTarget extends _CounterTarget {
  @override
  final String id;
  @override
  final String label;
  final List<_PieceEntry> pieces;

  const _ProjectTarget({
    required this.id,
    required this.label,
    required this.pieces,
  });
}

class _PatternTarget extends _CounterTarget {
  @override
  final String id;
  @override
  final String label;

  const _PatternTarget({required this.id, required this.label});
}

class _PieceEntry {
  final String id;
  final String shortName;
  final String fullName;

  const _PieceEntry({
    required this.id,
    required this.shortName,
    required this.fullName,
  });
}

class _CounterScreenState extends State<CounterScreen>
    with SingleTickerProviderStateMixin {
  final _projectStore = ProjectStore();
  List<_CounterTarget> _targets = const [];
  _CounterTarget? _selected;
  int _pieceIndex = 0;

  // Cached full CrochetPatterns by pattern ID.
  final Map<String, CrochetPattern> _loadedPatterns = {};
  // 0-based round index per pattern ID (equals rounds.length when complete).
  final Map<String, int> _roundProgress = {};
  bool _loadingPattern = false;

  late final AnimationController _popController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 240),
  );
  late final Animation<double> _popScale = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(begin: 1.0, end: 1.045)
          .chain(CurveTween(curve: Curves.easeOut)),
      weight: 45,
    ),
    TweenSequenceItem(
      tween: Tween(begin: 1.045, end: 1.0)
          .chain(CurveTween(curve: Curves.easeInOut)),
      weight: 55,
    ),
  ]).animate(_popController);

  @override
  void initState() {
    super.initState();
    _refresh();
    widget.changes?.addListener(_refresh);
  }

  @override
  void dispose() {
    widget.changes?.removeListener(_refresh);
    _popController.dispose();
    super.dispose();
  }

  void _triggerPop() {
    _popController.forward(from: 0);
  }

  Future<void> _refresh() async {
    final prefs = await SharedPreferences.getInstance();
    final projState = await _projectStore.load();
    List<PatternSummary> patterns = const [];
    try {
      final load = widget.loadPatterns ?? PatternRepository().listPatterns;
      patterns = await load();
    } catch (_) {}

    final targets = <_CounterTarget>[];

    // 1. Snowman project in live app (matches HomeScreen).
    if (widget.loadPatterns == null) {
      final snow = buildSnowmanPatterns();
      for (final p in snow) {
        _loadedPatterns[p.id] = p;
      }
      targets.add(
        _ProjectTarget(
          id: snowmanProjectId,
          label: 'Snowman',
          pieces: [
            for (final p in snow)
              _PieceEntry(
                id: p.id,
                shortName: _shortPieceName(p.name, 'Snowman'),
                fullName: p.name,
              ),
          ],
        ),
      );
    }

    // 2. User projects with at least one piece.
    for (final proj in projState.projects) {
      final members = patterns
          .where((p) => projState.projectIdFor(p.id) == proj.id)
          .toList();
      if (members.isEmpty) continue;
      targets.add(
        _ProjectTarget(
          id: proj.id,
          label: proj.name,
          pieces: [
            for (final m in members)
              _PieceEntry(
                id: m.id,
                shortName: _shortPieceName(m.name, proj.name),
                fullName: m.name,
              ),
          ],
        ),
      );
    }

    // 3. Standalone saved patterns.
    for (final p in patterns) {
      if (projState.projectIdFor(p.id) != null) continue;
      targets.add(_PatternTarget(id: p.id, label: p.name));
    }

    // Restore saved round progress for all targets.
    final restored = <String, int>{};
    for (final t in targets) {
      if (t is _ProjectTarget) {
        for (final pc in t.pieces) {
          restored[pc.id] = prefs.getInt('$_counterRoundPrefix${pc.id}') ?? 0;
        }
      } else if (t is _PatternTarget) {
        restored[t.id] = prefs.getInt('$_counterRoundPrefix${t.id}') ?? 0;
      }
    }

    final prevId = _selected?.id;
    final match = prevId == null
        ? null
        : targets.where((t) => t.id == prevId).firstOrNull;
    final nextSelected = match ?? (targets.isNotEmpty ? targets.first : null);

    if (!mounted) return;
    setState(() {
      _targets = targets;
      _selected = nextSelected;
      if (nextSelected is _ProjectTarget) {
        _pieceIndex = _pieceIndex.clamp(0, nextSelected.pieces.length - 1);
      } else {
        _pieceIndex = 0;
      }
      _roundProgress.addAll(restored);
    });

    await _ensureCurrentPatternLoaded();
  }

  String _shortPieceName(String pieceName, String projectName) {
    var trimmed = pieceName.trim();
    if (trimmed.toLowerCase().startsWith(projectName.toLowerCase())) {
      trimmed = trimmed.substring(projectName.length).trim();
    }
    trimmed = trimmed.replaceAll(RegExp(r'\s*\(.*?\)\s*'), '').trim();
    if (trimmed.isEmpty) return pieceName;
    return trimmed[0].toUpperCase() + trimmed.substring(1);
  }

  String? get _activePatternId {
    final s = _selected;
    if (s is _ProjectTarget && s.pieces.isNotEmpty) {
      return s.pieces[_pieceIndex.clamp(0, s.pieces.length - 1)].id;
    }
    if (s is _PatternTarget) return s.id;
    return null;
  }

  CrochetPattern? get _activePattern {
    final id = _activePatternId;
    if (id == null) return null;
    return _loadedPatterns[id] ?? findDummyPattern(id);
  }

  Future<void> _ensureCurrentPatternLoaded() async {
    final id = _activePatternId;
    if (id == null || _loadedPatterns.containsKey(id)) return;
    final dummy = findDummyPattern(id);
    if (dummy != null) {
      setState(() => _loadedPatterns[id] = dummy);
      return;
    }
    setState(() => _loadingPattern = true);
    try {
      final loaded = await PatternRepository().loadPattern(
        id,
        dummyStitchTypes,
      );
      if (!mounted) return;
      setState(() {
        _loadedPatterns[id] = loaded;
        _loadingPattern = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingPattern = false);
    }
  }

  Future<void> _selectTarget(_CounterTarget target) async {
    setState(() {
      _selected = target;
      _pieceIndex = 0;
    });
    await _ensureCurrentPatternLoaded();
  }

  Future<void> _selectPiece(int index) async {
    setState(() => _pieceIndex = index);
    await _ensureCurrentPatternLoaded();
  }

  Future<void> _setRoundIndex(int next) async {
    final pattern = _activePattern;
    final id = _activePatternId;
    if (pattern == null || id == null || pattern.rounds.isEmpty) return;

    final clamped = next.clamp(0, pattern.rounds.length);
    if (clamped == (_roundProgress[id] ?? 0)) return;
    _triggerPop();
    setState(() => _roundProgress[id] = clamped);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('$_counterRoundPrefix$id', clamped);
  }

  Future<void> _step(int delta) async {
    final id = _activePatternId;
    if (id == null) return;
    final current = _roundProgress[id] ?? 0;
    await _setRoundIndex(current + delta);
  }

  Future<void> _resetCurrent() async {
    final id = _activePatternId;
    if (id == null) return;
    setState(() => _roundProgress[id] = 0);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('$_counterRoundPrefix$id', 0);
  }

  Future<void> _openTargetPicker() async {
    if (_targets.isEmpty) return;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Pond.paper,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Choose a project',
                style: headingStyle.copyWith(fontSize: 21),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _targets.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final t = _targets[i];
                    final selected = t.id == _selected?.id;
                    final subtitle = switch (t) {
                      _ProjectTarget p =>
                        '${p.pieces.length} ${p.pieces.length == 1 ? 'piece' : 'pieces'}',
                      _PatternTarget _ => 'Single pattern',
                    };
                    final icon = switch (t) {
                      _ProjectTarget _ => Icons.layers_outlined,
                      _PatternTarget _ => Icons.description_outlined,
                    };
                    return Material(
                      color: selected ? Pond.darkGreen : Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                        side: BorderSide(
                          color: selected ? Pond.darkGreen : cardEdge,
                          width: 1.5,
                        ),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () {
                          Navigator.of(ctx).pop();
                          _selectTarget(t);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                icon,
                                size: 20,
                                color: selected ? Pond.beige : Pond.teal,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      t.label,
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        color: selected
                                            ? Pond.beige
                                            : Pond.darkGreen,
                                      ),
                                    ),
                                    Text(
                                      subtitle,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: selected
                                            ? Pond.beige.withValues(alpha: 0.72)
                                            : Pond.darkGreen.withValues(
                                                alpha: 0.55,
                                              ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (selected)
                                const Icon(
                                  Icons.check_rounded,
                                  color: Pond.beige,
                                  size: 20,
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatRound(PatternRound round, bool ukTerms) {
    if (round.blocks.isEmpty) return '(empty round)';
    var text = writtenRound(round);
    if (ukTerms) {
      text = text
          .replaceAll(RegExp(r'\btr\b'), 'dtr')
          .replaceAll(RegExp(r'\bdc\b'), 'tr')
          .replaceAll(RegExp(r'\bhdc\b'), 'htr')
          .replaceAll(RegExp(r'\bsc\b'), 'dc');
    }
    if (round.roundNumber == 1) return '$text in MR';
    return text;
  }

  bool _isPieceDone(String patternId) {
    final p = _loadedPatterns[patternId] ?? findDummyPattern(patternId);
    if (p == null || p.rounds.isEmpty) return false;
    return (_roundProgress[patternId] ?? 0) >= p.rounds.length;
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: AppSettings.useUkTerms,
      builder: (context, ukTerms, _) {
        final target = _selected;
        final pattern = _activePattern;
        final id = _activePatternId;
        final rounds = pattern?.rounds ?? const <PatternRound>[];

        final rawIdx = id == null ? 0 : (_roundProgress[id] ?? 0);
        final isDone = rounds.isNotEmpty && rawIdx >= rounds.length;
        final activeIdx = rounds.isEmpty
            ? 0
            : rawIdx.clamp(0, rounds.length - 1);
        final currentRound = rounds.isEmpty ? null : rounds[activeIdx];

        final progress = rounds.isEmpty
            ? 0.0
            : isDone
                ? 1.0
                : (activeIdx + 1) / rounds.length;

        final centerPrimary = rounds.isEmpty
            ? '—'
            : isDone
                ? 'Done'
                : 'R${activeIdx + 1}';

        final centerSecondary = rounds.isEmpty
            ? 'no rounds'
            : 'of ${rounds.length}';

        final hasNextPiece = target is _ProjectTarget &&
            _pieceIndex + 1 < target.pieces.length;

        final canReset = rawIdx > 0;

        return Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            bottom: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(
                  children: [
                    const TabPageHeader(title: 'Counter'),
                    Expanded(
                      child: target == null
                          ? _EmptyCounterState()
                          : ListView(
                              padding: EdgeInsets.fromLTRB(
                                20,
                                8,
                                20,
                                MediaQuery.paddingOf(context).bottom + 120,
                              ),
                              children: [
                                // Prominent Project Switcher Bar
                                _ProjectSwitcherBar(
                                  title: target.label,
                                  subtitle: target is _ProjectTarget
                                      ? '${target.pieces.length} ${target.pieces.length == 1 ? 'piece' : 'pieces'} · tap to switch'
                                      : '${rounds.length} ${rounds.length == 1 ? 'round' : 'rounds'} · tap to switch',
                                  isProject: target is _ProjectTarget,
                                  canSwitch: _targets.length > 1,
                                  onTap: _openTargetPicker,
                                ),

                                // Piece selector pills for multi-piece projects
                                if (target is _ProjectTarget) ...[
                                  const SizedBox(height: 10),
                                  SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    child: Row(
                                      children: [
                                        for (
                                          var i = 0;
                                          i < target.pieces.length;
                                          i++
                                        ) ...[
                                          if (i > 0) const SizedBox(width: 8),
                                          _PiecePill(
                                            label: target.pieces[i].shortName,
                                            selected: i == _pieceIndex,
                                            done: _isPieceDone(
                                              target.pieces[i].id,
                                            ),
                                            onTap: () => _selectPiece(i),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ],

                                const SizedBox(height: 14),

                                // Smooth Animated Progress Ring + (-) / (+)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 4,
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      _StepCircleButton(
                                        icon: Icons.remove_rounded,
                                        tooltip: 'Previous round',
                                        filled: false,
                                        onTap: () => _step(-1),
                                      ),
                                      const SizedBox(width: 22),
                                      GestureDetector(
                                        onTap: () => _step(1),
                                        child: ScaleTransition(
                                          scale: _popScale,
                                          child: _AnimatedProgressRing(
                                            progress: progress,
                                            primary: centerPrimary,
                                            secondary: centerSecondary,
                                            completed: isDone,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 22),
                                      _StepCircleButton(
                                        icon: Icons.add_rounded,
                                        tooltip: 'Next round',
                                        filled: true,
                                        onTap: () => _step(1),
                                      ),
                                    ],
                                  ),
                                ),

                                const SizedBox(height: 14),

                                // Bold Dark-Green Current Stitch + Total Count Bar
                                if (_loadingPattern)
                                  const Padding(
                                    padding: EdgeInsets.all(24),
                                    child: Center(
                                      child: CircularProgressIndicator(
                                        color: Pond.teal,
                                      ),
                                    ),
                                  )
                                else if (currentRound != null) ...[
                                  _SpotlightRoundBar(
                                    instruction: isDone
                                        ? 'Piece complete!'
                                        : _formatRound(currentRound, ukTerms),
                                    badge: isDone
                                        ? (hasNextPiece
                                              ? 'Next piece →'
                                              : 'Done ✓')
                                        : '${currentRound.stitchCount} sts',
                                    onTapBadge: isDone && hasNextPiece
                                        ? () => _selectPiece(_pieceIndex + 1)
                                        : null,
                                  ),

                                  const SizedBox(height: 12),

                                  // Full Pattern Rounds Roadmap
                                  _PatternRoundsCard(
                                    rounds: rounds,
                                    activeIndex: rawIdx,
                                    formatRound: (r) =>
                                        _formatRound(r, ukTerms),
                                    onTapRound: (idx) => _setRoundIndex(idx),
                                  ),
                                ] else
                                  Container(
                                    padding: const EdgeInsets.all(18),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: cardEdge,
                                        width: 1.5,
                                      ),
                                    ),
                                    child: Text(
                                      'This pattern has no rounds yet. Open it from Pattern Library to add rounds.',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                        color: Pond.darkGreen.withValues(
                                          alpha: 0.65,
                                        ),
                                      ),
                                    ),
                                  ),

                                if (canReset) ...[
                                  const SizedBox(height: 10),
                                  Center(
                                    child: TextButton.icon(
                                      onPressed: _resetCurrent,
                                      style: TextButton.styleFrom(
                                        foregroundColor: Pond.darkGreen
                                            .withValues(alpha: 0.58),
                                      ),
                                      icon: const Icon(
                                        Icons.refresh_rounded,
                                        size: 16,
                                      ),
                                      label: const Text(
                                        'Reset piece',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _EmptyCounterState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: cardEdge, width: 1.5),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.layers_outlined,
                size: 32,
                color: Pond.teal,
              ),
              const SizedBox(height: 12),
              const Text(
                'No projects to count yet',
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: Pond.darkGreen,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Create or import a pattern from Pattern Library and it will appear right here.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.4,
                  fontWeight: FontWeight.w600,
                  color: Pond.darkGreen.withValues(alpha: 0.62),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProjectSwitcherBar extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool isProject;
  final bool canSwitch;
  final VoidCallback onTap;

  const _ProjectSwitcherBar({
    required this.title,
    required this.subtitle,
    required this.isProject,
    required this.canSwitch,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Squish(
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: cardEdge, width: 1.5),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: Pond.beige,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    isProject
                        ? Icons.layers_outlined
                        : Icons.description_outlined,
                    size: 19,
                    color: Pond.darkGreen,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: Pond.darkGreen,
                        ),
                      ),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Pond.darkGreen.withValues(alpha: 0.52),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Pond.paper,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        canSwitch ? 'Switch' : 'Selected',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: Pond.teal,
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        size: 16,
                        color: Pond.teal,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PiecePill extends StatelessWidget {
  final String label;
  final bool selected;
  final bool done;
  final VoidCallback onTap;

  const _PiecePill({
    required this.label,
    required this.selected,
    required this.done,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Squish(
      child: Material(
        color: selected ? Pond.darkGreen : Colors.white,
        shape: StadiumBorder(
          side: BorderSide(
            color: selected ? Pond.darkGreen : cardEdge,
            width: 1.5,
          ),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (done) ...[
                  Icon(
                    Icons.check_rounded,
                    size: 14,
                    color: selected ? Pond.beige : AppColors.moss,
                  ),
                  const SizedBox(width: 4),
                ],
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: selected ? Pond.beige : Pond.darkGreen,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StepCircleButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool filled;
  final VoidCallback onTap;

  const _StepCircleButton({
    required this.icon,
    required this.tooltip,
    required this.filled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Squish(
      child: Tooltip(
        message: tooltip,
        child: Material(
          color: filled ? Pond.darkGreen : Colors.white,
          shape: CircleBorder(
            side: filled
                ? BorderSide.none
                : const BorderSide(color: cardEdge, width: 1.5),
          ),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 48,
              height: 48,
              child: Icon(
                icon,
                size: 23,
                color: filled ? Pond.beige : Pond.darkGreen,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AnimatedProgressRing extends StatelessWidget {
  final double progress;
  final String primary;
  final String secondary;
  final bool completed;

  const _AnimatedProgressRing({
    required this.progress,
    required this.primary,
    required this.secondary,
    required this.completed,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: progress),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
      builder: (context, animatedProgress, _) {
        return SizedBox(
          width: 136,
          height: 136,
          child: CustomPaint(
            painter: _RingPainter(
              progress: animatedProgress,
              color: completed ? AppColors.moss : Pond.teal,
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    primary,
                    style: TextStyle(
                      fontSize: primary.length > 3 ? 26 : 36,
                      fontWeight: FontWeight.w900,
                      height: 1.05,
                      letterSpacing: -0.8,
                      color: completed ? AppColors.moss : Pond.darkGreen,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    secondary,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Pond.darkGreen.withValues(alpha: 0.52),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  final Color color;

  const _RingPainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const stroke = 10.5;
    final radius = size.width / 2 - stroke / 2;

    canvas.drawCircle(center, radius, Paint()..color = Colors.white);

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = Pond.darkGreen.withValues(alpha: 0.09)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );

    if (progress <= 0) return;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress.clamp(0.0, 1.0),
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) =>
      old.progress != progress || old.color != color;
}

class _SpotlightRoundBar extends StatelessWidget {
  final String instruction;
  final String badge;
  final VoidCallback? onTapBadge;

  const _SpotlightRoundBar({
    required this.instruction,
    required this.badge,
    this.onTapBadge,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
      decoration: BoxDecoration(
        color: Pond.darkGreen,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              instruction,
              style: const TextStyle(
                fontSize: 21,
                height: 1.2,
                fontWeight: FontWeight.w900,
                color: Pond.beige,
              ),
            ),
          ),
          const SizedBox(width: 12),
          GestureDetector(
            onTap: onTapBadge,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
              decoration: BoxDecoration(
                color: Pond.beige,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                badge,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w900,
                  color: Pond.darkGreen,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PatternRoundsCard extends StatelessWidget {
  final List<PatternRound> rounds;
  final int activeIndex;
  final String Function(PatternRound) formatRound;
  final ValueChanged<int> onTapRound;

  const _PatternRoundsCard({
    required this.rounds,
    required this.activeIndex,
    required this.formatRound,
    required this.onTapRound,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: cardEdge, width: 1.5),
      ),
      child: Column(
        children: [
          for (var i = 0; i < rounds.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                thickness: 1,
                color: Pond.darkGreen.withValues(alpha: 0.07),
              ),
            _RoundRowTile(
              roundNumber: rounds[i].roundNumber,
              text: formatRound(rounds[i]),
              stitches: rounds[i].stitchCount,
              done: i < activeIndex,
              active: i == activeIndex,
              onTap: () => onTapRound(i),
            ),
          ],
        ],
      ),
    );
  }
}

class _RoundRowTile extends StatelessWidget {
  final int roundNumber;
  final String text;
  final int stitches;
  final bool done;
  final bool active;
  final VoidCallback onTap;

  const _RoundRowTile({
    required this.roundNumber,
    required this.text,
    required this.stitches,
    required this.done,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        color: active ? Pond.teal.withValues(alpha: 0.08) : Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          children: [
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: done
                    ? AppColors.mossSoft
                    : active
                        ? Pond.teal
                        : Pond.paper,
              ),
              child: done
                  ? const Icon(
                      Icons.check_rounded,
                      size: 14,
                      color: AppColors.moss,
                    )
                  : Text(
                      '$roundNumber',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: active
                            ? Colors.white
                            : Pond.darkGreen.withValues(alpha: 0.55),
                      ),
                    ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: active ? FontWeight.w900 : FontWeight.w700,
                  decoration: done ? TextDecoration.lineThrough : null,
                  color: done
                      ? Pond.darkGreen.withValues(alpha: 0.42)
                      : Pond.darkGreen,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '$stitches sts',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: active
                    ? Pond.teal
                    : Pond.darkGreen.withValues(alpha: 0.48),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
