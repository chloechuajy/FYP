// Pattern builder, row-counter style.
// Pick a round, then tap stitches on the keypad (or type the whole round).
// The keypad shows how many stitches are left, offers "Repeat ×n" once you've
// tapped one repeat, and "Fill with n sc" to finish a round. Rounds that
// don't add up say why, with a one-tap fix where there is an obvious one.
//
// This file holds the state and the actions. The pieces of UI live in
// widgets/builder/, and the logic they share (reading and writing rounds,
// checking counts, folding identical rounds) in builder/.

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../builder/round_check.dart';
import '../builder/round_runs.dart';
import '../builder/round_text.dart';
import '../data/dummy_data.dart';
import '../data/pattern_repository.dart';
import '../models/pattern_models.dart';
import '../theme.dart';
import '../widgets/builder/round_row.dart';
import '../widgets/builder/round_sheets.dart';
import '../widgets/builder/stitch_keypad.dart';
import 'results_screen.dart';

class StepBuilderScreen extends StatefulWidget {
  /// Open an unsaved pattern (new or the sample)...
  final CrochetPattern? initialPattern;

  /// ...or load a saved one by id.
  final String? patternId;

  const StepBuilderScreen({super.key, this.initialPattern, this.patternId});

  @override
  State<StepBuilderScreen> createState() => _StepBuilderScreenState();
}

const _preferredOrder = ['sc', 'inc', 'dec', 'hdc', 'dc', 'tr', 'sl st', 'ch'];

int _byPreferredOrder(StitchType a, StitchType b) {
  int rank(StitchType t) {
    final i = _preferredOrder.indexOf(t.abbreviation);
    return i == -1 ? 999 : i;
  }

  final byRank = rank(a).compareTo(rank(b));
  return byRank != 0 ? byRank : a.abbreviation.compareTo(b.abbreviation);
}

class _StepBuilderScreenState extends State<StepBuilderScreen> {
  final _repository = PatternRepository();
  final _scroll = ScrollController();
  final _history = <List<PatternRound>>[];
  final _rowKeys = <String, GlobalKey>{};
  CrochetPattern? _pattern;
  List<StitchType> _types = dummyStitchTypes;
  bool _typesFromServer = false;
  bool _saving = false;
  String? _loadError;
  int _active = 0;
  int _seq = 0;

  String _newId() => 'local-${DateTime.now().microsecondsSinceEpoch}-${_seq++}';

  @override
  void initState() {
    super.initState();
    final p = widget.initialPattern;
    _pattern = p;
    if (p != null && p.rounds.isNotEmpty) _active = p.rounds.length - 1;
    _init();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    await _loadStitchTypes();
    final id = widget.patternId;
    if (id == null) return;
    try {
      final loaded = await _repository.loadPattern(id, _types);
      if (!mounted) return;
      setState(() {
        _pattern = loaded;
        _active = loaded.rounds.isEmpty ? 0 : loaded.rounds.length - 1;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadError = 'Could not open this pattern: $e');
    }
  }

  Future<void> _loadStitchTypes() async {
    try {
      final rows = await Supabase.instance.client.from('stitch_types').select();
      final fetched = [for (final r in rows) StitchType.fromMap(r)]
        ..sort(_byPreferredOrder);
      if (!mounted || fetched.isEmpty) return;
      setState(() {
        _types = fetched;
        _typesFromServer = true;
        final p = _pattern;
        if (p != null) _useServerTypes(p);
      });
    } catch (e) {
      // This can fail before the first frame (e.g. no backend at all), when a
      // snackbar can't be shown yet, so show it once the screen is up.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _snack('Could not load stitch types, using the built-in list.');
        }
      });
    }
  }

  /// The sample pattern uses built-in stitch types; swap in the database ones
  /// (same abbreviation) so it can be saved and calibrated.
  void _useServerTypes(CrochetPattern p) {
    final byAbbreviation = {for (final t in _types) t.abbreviation: t};
    for (final round in p.rounds) {
      for (final b in round.blocks) {
        final match = byAbbreviation[b.stitchType.abbreviation];
        if (match != null) b.stitchType = match;
      }
    }
  }

  void _snack(String message, {SnackBarAction? action}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 3),
          action: action,
        ),
      );
  }

  StitchType? _type(String abbreviation) {
    for (final t in _types) {
      if (t.abbreviation == abbreviation) return t;
    }
    return null;
  }

  // ------------------------------------------------------------ state helpers

  List<PatternRound> get _rounds => _pattern!.rounds;

  PatternRound? get _activeRound =>
      _active >= 0 && _active < _rounds.length ? _rounds[_active] : null;

  /// Stitches made by the round before [index] (null for the first round).
  int? _previousCount(int index) =>
      index <= 0 ? null : _rounds[index - 1].stitchCount;

  StitchBlock _block(StitchType t, int count, [String? groupId]) => StitchBlock(
    id: _newId(),
    stitchType: t,
    repeatCount: count,
    sequenceOrder: 0,
    groupId: groupId,
  );

  /// Saves a copy for Undo. Call before every change.
  void _remember() {
    _history.add([for (final r in _rounds) copyRound(r)]);
    if (_history.length > 60) _history.removeAt(0);
  }

  /// Applies a change, keeps numbering tidy, and redraws.
  void _change(VoidCallback edit) {
    _remember();
    setState(() {
      edit();
      final p = _pattern!;
      for (var i = 0; i < p.rounds.length; i++) {
        final round = p.rounds[i];
        round.roundNumber = i + 1;
        for (var j = 0; j < round.blocks.length; j++) {
          round.blocks[j].sequenceOrder = j;
        }
      }
      if (_active >= p.rounds.length) _active = p.rounds.length - 1;
      if (_active < 0) _active = 0;
    });
  }

  GlobalKey _keyFor(PatternRound round) =>
      _rowKeys.putIfAbsent(round.id, GlobalKey.new);

  /// Scrolls so the round at [index] is on screen (after the next frame).
  void _reveal(int index) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || index >= _rounds.length) return;
      final ctx = _rowKeys[_rounds[index].id]?.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 250),
          alignment: 0.3,
        );
      } else if (_scroll.hasClients && index == _rounds.length - 1) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _select(int index) {
    setState(() => _active = index);
    _reveal(index);
  }

  /// If the loose stitches at the end of the active round are one repeat,
  /// how many times would they fit in the stitches of the round before?
  ({int start, int times})? _repeatPlan() {
    final round = _activeRound;
    if (round == null) return null;
    final prev = _previousCount(_active);
    if (prev == null) return null;

    var start = round.blocks.length;
    while (start > 0 && round.blocks[start - 1].groupId == null) {
      start--;
    }
    final repeat = round.blocks.sublist(start);
    if (repeat.isEmpty) return null;

    final repeatUses = repeat.fold<int>(
      0,
      (s, b) => s + b.repeatCount * b.stitchType.consumes,
    );
    if (repeatUses == 0) return null;
    final usedBefore = round.counts.consumed - repeatUses;
    final times = (prev - usedBefore) ~/ repeatUses;
    if (times < 2) return null;
    return (start: start, times: times);
  }

  // ------------------------------------------------------------ actions

  void _startWithRing() {
    final sc = _type('sc');
    if (sc == null) return;
    _change(() {
      _rounds.add(
        PatternRound(
          id: _newId(),
          roundNumber: 1,
          joinType: 'spiral',
          blocks: [_block(sc, 6)],
        ),
      );
      _active = 0;
    });
  }

  void _startEmpty() {
    _change(() {
      _rounds.add(
        PatternRound(
          id: _newId(),
          roundNumber: 1,
          joinType: 'spiral',
          blocks: [],
        ),
      );
      _active = 0;
    });
  }

  void _nextRound() {
    _change(() {
      _rounds.add(
        PatternRound(
          id: _newId(),
          roundNumber: 0,
          joinType: 'spiral',
          blocks: [],
        ),
      );
      _active = _rounds.length - 1;
    });
    _reveal(_active);
  }

  /// Adds [count] of [t] to the end of [round], merging with a matching loose block.
  void _append(PatternRound round, StitchType t, int count) {
    final last = round.blocks.isEmpty ? null : round.blocks.last;
    if (last != null && last.groupId == null && last.stitchType.id == t.id) {
      last.repeatCount += count;
    } else {
      round.blocks.add(_block(t, count));
    }
  }

  void _tapStitch(StitchType t, [int count = 1]) {
    final round = _activeRound;
    if (round == null) return;
    _change(() => _append(round, t, count));
  }

  Future<void> _askHowMany(StitchType t) async {
    final controller = TextEditingController();
    final n = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('How many ${t.abbreviation}?'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(border: OutlineInputBorder()),
          onSubmitted: (s) => Navigator.of(ctx).pop(int.tryParse(s.trim())),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(ctx).pop(int.tryParse(controller.text.trim())),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (n != null && n > 0 && mounted) _tapStitch(t, n);
  }

  void _repeatToEnd() {
    final round = _activeRound;
    final plan = _repeatPlan();
    if (round == null || plan == null) return;
    _change(() {
      final gid = _newId();
      round.groups[gid] = RepeatGroup(id: gid, repeatCount: plan.times);
      for (var i = plan.start; i < round.blocks.length; i++) {
        round.blocks[i].groupId = gid;
      }
    });
  }

  /// Backspace: takes off the last stitch. If the round ends in a repeat,
  /// the repeat opens back up into one copy of its stitches.
  void _removeLast() {
    final round = _activeRound;
    if (round == null || round.blocks.isEmpty) return;
    final last = round.blocks.last;
    _change(() {
      final gid = last.groupId;
      if (gid != null) {
        round.groups.remove(gid);
        for (final b in round.blocks) {
          if (b.groupId == gid) b.groupId = null;
        }
      } else if (last.repeatCount > 1) {
        last.repeatCount -= 1;
      } else {
        round.blocks.removeLast();
      }
    });
  }

  /// Shortcuts for an empty round: grow, keep or shrink by the number of
  /// stitches in round 1 (usually 6), spread evenly.
  List<KeypadShortcut> _shortcuts() {
    final round = _activeRound;
    final prev = _previousCount(_active);
    final sc = _type('sc'), inc = _type('inc'), dec = _type('dec');
    if (round == null || prev == null || sc == null) return const [];
    final step = _rounds.first.stitchCount >= 3 ? _rounds.first.stitchCount : 6;
    final fits = prev % step == 0;
    return [
      if (inc != null && fits && prev >= step)
        KeypadShortcut(
          Icons.trending_up,
          'Grow to ${prev + step}',
          () => _preset(round, prev, step, inc, sc),
        ),
      KeypadShortcut(
        Icons.trending_flat,
        'Keep $prev',
        () => _change(() => round.blocks.add(_block(sc, prev))),
      ),
      if (dec != null && fits && prev >= 2 * step)
        KeypadShortcut(
          Icons.trending_down,
          'Shrink to ${prev - step}',
          () => _preset(round, prev, step, dec, sc),
        ),
    ];
  }

  /// (k sc, inc) × step grows by step; (k sc, dec) × step shrinks by step.
  void _preset(
    PatternRound round,
    int prev,
    int step,
    StitchType shaping,
    StitchType sc,
  ) {
    final between = prev ~/ step - shaping.consumes;
    _change(() {
      final gid = _newId();
      round.groups[gid] = RepeatGroup(id: gid, repeatCount: step);
      if (between > 0) round.blocks.add(_block(sc, between, gid));
      round.blocks.add(_block(shaping, 1, gid));
    });
  }

  void _undo() {
    if (_history.isEmpty) return;
    setState(() {
      _pattern!.rounds = _history.removeLast();
      if (_active >= _rounds.length) _active = _rounds.length - 1;
      if (_active < 0) _active = 0;
    });
  }

  void _deleteRoundWithUndo(int index) {
    _change(() {
      _rounds.removeAt(index);
      if (_active >= index && _active > 0) _active--;
    });
    _snack(
      'Round ${index + 1} deleted.',
      action: SnackBarAction(label: 'Undo', onPressed: _undo),
    );
  }

  /// Adds [copies] identical rounds straight after round [index].
  void _duplicateRound(int index, int copies) {
    final source = _rounds[index];
    _change(() {
      for (var i = 0; i < copies; i++) {
        _rounds.insert(index + 1 + i, copyRoundWithNewIds(source, _newId));
      }
      _active = index + copies;
    });
    _reveal(_active);
    if (copies > 1) {
      _snack('Added $copies more rounds like round ${index + 1}.');
    }
  }

  Future<void> _roundActions(int index) async {
    final action = await showRoundActions(context, _rounds[index]);
    if (!mounted || action == null) return;
    switch (action) {
      case DuplicateRound(:final copies):
        _duplicateRound(index, copies);
      case TypeRound():
        await _typeRound(index);
      case ClearRound():
        _change(() {
          _rounds[index].blocks.clear();
          _rounds[index].groups.clear();
          _active = index;
        });
      case DeleteRound():
        _deleteRoundWithUndo(index);
    }
  }

  /// Type round [index] (or, with no rounds yet, round 1) in one go.
  Future<void> _typeRound(int index) async {
    final exists = index < _rounds.length;
    final round = exists ? _rounds[index] : null;
    final parsed = await showTypeRound(
      context,
      roundNumber: index + 1,
      previous: exists ? _previousCount(index) : null,
      initial: round == null || round.blocks.isEmpty ? '' : writtenRound(round),
      types: _types,
      newId: _newId,
    );
    if (!mounted || parsed == null) return;
    _change(() {
      if (round == null) {
        _rounds.add(
          PatternRound(
            id: _newId(),
            roundNumber: 1,
            joinType: 'spiral',
            blocks: parsed.blocks,
            groups: parsed.groups,
          ),
        );
      } else {
        round.blocks = parsed.blocks;
        round.groups = parsed.groups;
      }
      _active = index;
    });
  }

  Future<void> _editPiece(PatternRound round, RoundPiece piece) async {
    final gid = piece.groupId;
    final remove = await showEditPiece(
      context,
      round: round,
      piece: piece,
      onCount: (v) => _change(() {
        if (gid != null) {
          round.groups[gid]?.repeatCount = v;
        } else {
          piece.blocks.single.repeatCount = v;
        }
      }),
    );
    if (remove == true && mounted) {
      _change(() {
        round.blocks.removeWhere((b) => piece.blocks.contains(b));
        if (gid != null) round.groups.remove(gid);
      });
    }
  }

  /// A one-tap fix for a round whose count doesn't match the round before.
  RoundFix? _fixFor(int index, RoundCheck check) {
    final round = _rounds[index];
    switch (check.state) {
      case RoundState.short:
        // On the active round the keypad already offers "Fill with n sc".
        final sc = _type('sc');
        if (index == _active || sc == null) return null;
        final n = check.difference;
        return RoundFix(
          'Add $n sc at the end',
          () => _change(() => _append(round, sc, n)),
        );
      case RoundState.over:
        final counts = trimFromEnd(round, check.difference);
        if (counts == null) return null;
        return RoundFix('Take ${check.difference} off the end', () {
          _change(() {
            for (var k = 0; k < counts.length; k++) {
              round.blocks[k].repeatCount = counts[k];
            }
            round.blocks.removeWhere((b) => b.repeatCount == 0);
          });
        });
      default:
        return null;
    }
  }

  Future<void> _save() async {
    final p = _pattern!;
    if (!_typesFromServer) {
      _snack(
        'Stitch types have not loaded from the database yet, so this cannot be saved.',
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await _repository.savePattern(p);
      if (!mounted) return;
      _snack('Saved "${p.name}".');
    } catch (e) {
      if (!mounted) return;
      _snack('Save failed: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// Opens the report, or, if a round doesn't add up, takes you to it instead.
  void _check() {
    final checks = checkRounds(_rounds);
    final bad = checks.indexWhere((c) => !c.isFine);
    if (bad != -1) {
      _select(bad);
      final c = checks[bad];
      _snack(
        'Round ${c.roundNumber} needs fixing first: ${c.note(active: false) ?? ''}',
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ResultsScreen(pattern: _pattern!)),
    );
  }

  Future<void> _openWritten() async {
    final index = await showWrittenPattern(context, _pattern!);
    if (index != null && mounted) _select(index);
  }

  // ------------------------------------------------------------ UI

  @override
  Widget build(BuildContext context) {
    final p = _pattern;
    if (p == null) {
      return Scaffold(
        appBar: AppBar(backgroundColor: AppColors.linen),
        body: Center(
          child: _loadError == null
              ? const CircularProgressIndicator()
              : Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(_loadError!),
                ),
        ),
      );
    }

    final text = Theme.of(context).textTheme;
    final checks = checkRounds(p.rounds);
    // The round you are still filling in isn't worth a warning yet.
    bool inProgress(int i, RoundCheck c) =>
        i == _active &&
        (c.state == RoundState.empty || c.state == RoundState.short);
    final allFine =
        checks.isNotEmpty &&
        checks.indexed.every((e) => e.$2.isFine || inProgress(e.$1, e.$2));

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.linen,
        title: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
            Text(
              '${yarnLabel(p.yarnWeightCategory)}, ${hookLabel(p.hookSizeMm)}',
              style: text.bodySmall,
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Undo',
            onPressed: _history.isEmpty ? null : _undo,
            icon: const Icon(Icons.undo),
          ),
          IconButton(
            tooltip: 'Save',
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save_outlined),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton.tonal(
              onPressed: p.rounds.isEmpty ? null : _check,
              child: Text(allFine || p.rounds.isEmpty ? 'Check' : 'Check ⚠'),
            ),
          ),
        ],
      ),
      body: p.rounds.isEmpty ? _emptyState() : _roundList(checks),
      bottomNavigationBar: p.rounds.isEmpty
          ? StartKeypad(
              onMagicRing: _type('sc') == null ? null : _startWithRing,
              onEmpty: _startEmpty,
              onType: () => _typeRound(0),
            )
          : _keypad(checks[_active]),
    );
  }

  Widget _emptyState() {
    final text = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          'Most amigurumi starts with 6 single crochet in a magic ring.\n'
          'Start there, or make your own first round.',
          textAlign: TextAlign.center,
          style: text.bodyLarge?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            height: 1.5,
          ),
        ),
      ),
    );
  }

  Widget _roundList(List<RoundCheck> checks) {
    final runs = runsOf(_rounds, checks, active: _active);
    return ListView(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      children: [
        for (final run in runs)
          if (run.isFolded)
            FoldedRunRow(
              key: _keyFor(_rounds[run.first]),
              first: _rounds[run.first],
              last: _rounds[run.last],
              onTap: () => _select(run.first),
            )
          else
            _dismissibleRow(run.first, checks[run.first]),
        Center(
          child: TextButton.icon(
            onPressed: _openWritten,
            icon: const Icon(Icons.notes),
            label: const Text('See the written pattern'),
          ),
        ),
      ],
    );
  }

  Widget _dismissibleRow(int i, RoundCheck check) {
    final round = _rounds[i];
    final scheme = Theme.of(context).colorScheme;
    return Dismissible(
      key: ValueKey('dismiss-${round.id}'),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => _deleteRoundWithUndo(i),
      background: Container(
        margin: const EdgeInsets.only(bottom: 10, left: 44),
        padding: const EdgeInsets.only(right: 20),
        alignment: Alignment.centerRight,
        decoration: BoxDecoration(
          color: scheme.errorContainer,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Delete',
              style: TextStyle(
                color: scheme.onErrorContainer,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.delete_outline, color: scheme.onErrorContainer),
          ],
        ),
      ),
      child: RoundRow(
        key: _keyFor(round),
        round: round,
        check: check,
        isActive: i == _active,
        isFirst: i == 0,
        fix: _fixFor(i, check),
        onSelect: () => setState(() => _active = i),
        onOptions: () => _roundActions(i),
        onEditPiece: (piece) => _editPiece(round, piece),
      ),
    );
  }

  Widget _keypad(RoundCheck check) {
    final round = _activeRound!;
    final plan = _repeatPlan();
    final sc = _type('sc');
    final left = check.state == RoundState.short ? check.difference : 0;
    return StitchKeypad(
      check: check,
      roundIsEmpty: round.blocks.isEmpty,
      types: _types,
      shortcuts: round.blocks.isEmpty ? _shortcuts() : const [],
      repeatTimes: plan?.times,
      fillLabel: left > 0 && sc != null ? 'Fill with $left sc' : null,
      onStitch: _tapStitch,
      onStitchHold: _askHowMany,
      onRemoveLast: _removeLast,
      onRepeat: _repeatToEnd,
      onFill: () {
        if (sc != null) _tapStitch(sc, left);
      },
      onNextRound: _nextRound,
      onType: () => _typeRound(_active),
    );
  }
}
