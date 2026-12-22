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
import '../calculator/calculator.dart';
import '../data/app_settings.dart';
import '../data/dummy_data.dart';
import '../data/pattern_repository.dart';
import '../models/pattern_models.dart';
import '../theme.dart';
import '../widgets/brand/paper_background.dart';
import '../widgets/builder/round_row.dart';
import '../widgets/builder/round_sheets.dart';
import '../widgets/builder/stitch_3d_preview.dart';
import '../widgets/builder/stitch_keypad.dart';
import 'home_screen.dart';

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
  int _tab = 0; // 0 = Pattern, 1 = 3D, 2 = Materials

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

  Future<void> _openWritten() async {
    final index = await showWrittenPattern(context, _pattern!);
    if (index != null && mounted) {
      setState(() => _tab = 0);
      _select(index);
    }
  }

  Future<void> _editPatternDetails() async {
    final p = _pattern;
    if (p == null) return;
    final result = await editPatternDetailsDialog(context, pattern: p);
    if (result == null || !mounted) return;
    setState(() {
      p.name = result.name;
      p.hookSizeMm = result.hookSizeMm;
      p.yarnWeightCategory = result.yarnWeightCategory;
    });
    if (isSavedId(p.id) && _typesFromServer) {
      await _save();
    } else {
      _snack('Updated "${p.name}".');
    }
  }

  Future<void> _deletePattern() async {
    final p = _pattern;
    if (p == null) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: Pond.paper,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          'Delete "${p.name}"?',
          style: headingStyle.copyWith(fontSize: 20),
        ),
        content: Text(
          'This piece will be permanently removed from your library.',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Pond.darkGreen.withValues(alpha: 0.72),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            style: TextButton.styleFrom(foregroundColor: Pond.darkGreen),
            child: const Text(
              'Cancel',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFB0605A),
              foregroundColor: Colors.white,
            ),
            child: const Text(
              'Delete',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    try {
      await _repository.deletePattern(p.id);
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      _snack('Could not delete: $e');
    }
  }

  // ------------------------------------------------------------ UI

  @override
  Widget build(BuildContext context) {
    final p = _pattern;
    if (p == null) {
      return Scaffold(
        body: PaperBackground(
          child: Center(
            child: _loadError == null
                ? const CircularProgressIndicator(color: Pond.teal)
                : Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(_loadError!),
                  ),
          ),
        ),
      );
    }

    final checks = checkRounds(p.rounds);
    final activeRoundNum =
        p.rounds.isEmpty ? null : p.rounds[_active].roundNumber;

    return ValueListenableBuilder<bool>(
      valueListenable: AppSettings.useUkTerms,
      builder: (context, ukTerms, _) {
        return Scaffold(
          backgroundColor: Pond.paper,
          body: PaperBackground(
            child: SafeArea(
              bottom: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Column(
                    children: [
                      // Variation C: Dark-Green Editorial Framed Header with
                      // Pattern | 3D | Materials tabs tucked inside.
                      Container(
                        padding: const EdgeInsets.fromLTRB(8, 10, 14, 14),
                        decoration: const BoxDecoration(
                          color: Pond.darkGreen,
                          borderRadius: BorderRadius.vertical(
                            bottom: Radius.circular(26),
                          ),
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                IconButton(
                                  tooltip: 'Back',
                                  icon: const Icon(
                                    Icons.arrow_back_rounded,
                                    color: Pond.beige,
                                  ),
                                  onPressed: () => Navigator.of(context).pop(),
                                ),
                                Expanded(
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(10),
                                    onTap: _editPatternDetails,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 4,
                                        horizontal: 2,
                                      ),
                                      child: Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              p.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontFamily: bodyFont,
                                                fontSize: 18.5,
                                                fontWeight: FontWeight.w800,
                                                letterSpacing: -0.3,
                                                color: Pond.beige,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 5),
                                          Icon(
                                            Icons.edit_outlined,
                                            size: 14,
                                            color: Pond.beige.withValues(
                                              alpha: 0.62,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Tooltip(
                                  message: 'Written pattern',
                                  child: Material(
                                    color: Pond.beige.withValues(alpha: 0.14),
                                    shape: const CircleBorder(),
                                    child: InkWell(
                                      customBorder: const CircleBorder(),
                                      onTap: p.rounds.isEmpty
                                          ? null
                                          : _openWritten,
                                      child: SizedBox(
                                        width: 34,
                                        height: 34,
                                        child: Icon(
                                          Icons.description_outlined,
                                          size: 17,
                                          color: p.rounds.isEmpty
                                              ? Pond.beige.withValues(
                                                  alpha: 0.35,
                                                )
                                              : Pond.beige,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Tooltip(
                                  message: 'Save',
                                  child: Material(
                                    color: Pond.beige,
                                    shape: const StadiumBorder(),
                                    child: InkWell(
                                      customBorder: const StadiumBorder(),
                                      onTap: _saving ? null : _save,
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 13,
                                          vertical: 7,
                                        ),
                                        child: _saving
                                            ? const SizedBox(
                                                width: 14,
                                                height: 14,
                                                child:
                                                    CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                      color: Pond.darkGreen,
                                                    ),
                                              )
                                            : const Text(
                                                'Save',
                                                style: TextStyle(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w900,
                                                  color: Pond.darkGreen,
                                                ),
                                              ),
                                      ),
                                    ),
                                  ),
                                ),
                                PopupMenuButton<String>(
                                  tooltip: 'More options',
                                  color: Pond.paper,
                                  surfaceTintColor: Colors.transparent,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  icon: Icon(
                                    Icons.more_vert_rounded,
                                    size: 20,
                                    color: Pond.beige.withValues(alpha: 0.85),
                                  ),
                                  onSelected: (value) {
                                    if (value == 'edit') {
                                      _editPatternDetails();
                                    } else if (value == 'delete') {
                                      _deletePattern();
                                    }
                                  },
                                  itemBuilder: (_) => [
                                    const PopupMenuItem(
                                      value: 'edit',
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.edit_outlined,
                                            size: 18,
                                            color: Pond.darkGreen,
                                          ),
                                          SizedBox(width: 10),
                                          Text(
                                            'Edit piece details',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              color: Pond.darkGreen,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const PopupMenuItem(
                                      value: 'delete',
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.delete_outline_rounded,
                                            size: 18,
                                            color: Color(0xFFB0605A),
                                          ),
                                          SizedBox(width: 10),
                                          Text(
                                            'Delete piece',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              color: Color(0xFFB0605A),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: Pond.beige.withValues(alpha: 0.13),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Row(
                                  children: [
                                    _HeaderTab(
                                      label: 'Pattern',
                                      selected: _tab == 0,
                                      onTap: () => setState(() => _tab = 0),
                                    ),
                                    _HeaderTab(
                                      label: '3D',
                                      selected: _tab == 1,
                                      onTap: () => setState(() => _tab = 1),
                                    ),
                                    _HeaderTab(
                                      label: 'Materials',
                                      selected: _tab == 2,
                                      onTap: () => setState(() => _tab = 2),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 10),

                      Expanded(
                        child: switch (_tab) {
                          0 => p.rounds.isEmpty
                              ? _emptyState()
                              : _roundList(checks),
                          1 => Stitch3DPreview(
                              pattern: p,
                              activeRoundNumber: activeRoundNum,
                              useUkTerms: ukTerms,
                            ),
                          _ => _materialsTab(p, checks),
                        },
                      ),

                      // Floating uniform keyboard only on the Pattern tab
                      if (_tab == 0)
                        p.rounds.isEmpty
                            ? StartKeypad(
                                onMagicRing: _type('sc') == null
                                    ? null
                                    : _startWithRing,
                                onEmpty: _startEmpty,
                                onType: () => _typeRound(0),
                              )
                            : _keypad(checks[_active], ukTerms),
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

  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: cardEdge, width: 1.5),
          ),
          child: Text(
            'Most amigurumi starts with 6 single crochet in a magic ring.\n'
            'Start there, or make your own first round.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Pond.darkGreen.withValues(alpha: 0.65),
              height: 1.5,
            ),
          ),
        ),
      ),
    );
  }

  Widget _roundList(List<RoundCheck> checks) {
    final runs = runsOf(_rounds, checks, active: _active);
    return ListView(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
      children: [
        // Single unified crisp white pattern sheet (no side bars, no bubbles)
        Material(
          color: Colors.white,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: cardEdge, width: 1.5),
          ),
          child: Column(
            children: [
              for (var rIdx = 0; rIdx < runs.length; rIdx++) ...[
                if (rIdx > 0)
                  Divider(
                    height: 1,
                    thickness: 1,
                    color: Pond.darkGreen.withValues(alpha: 0.07),
                  ),
                if (runs[rIdx].isFolded)
                  FoldedRunRow(
                    key: _keyFor(_rounds[runs[rIdx].first]),
                    first: _rounds[runs[rIdx].first],
                    last: _rounds[runs[rIdx].last],
                    onTap: () => _select(runs[rIdx].first),
                  )
                else
                  _dismissibleRow(runs[rIdx].first, checks[runs[rIdx].first]),
              ],
              Divider(
                height: 1,
                thickness: 1,
                color: Pond.darkGreen.withValues(alpha: 0.07),
              ),
              InkWell(
                onTap: _nextRound,
                child: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add_rounded, size: 18, color: Pond.teal),
                      SizedBox(width: 4),
                      Text(
                        'Add round',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: Pond.teal,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _materialsTab(CrochetPattern p, List<RoundCheck> checks) {
    if (p.rounds.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Text(
            'Add at least one round on the Pattern tab to calculate materials.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Pond.darkGreen.withValues(alpha: 0.55),
            ),
          ),
        ),
      );
    }

    final bad = checks.indexWhere((c) => !c.isFine);
    if (bad != -1) {
      final c = checks[bad];
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: AppColors.rose.withValues(alpha: 0.4),
                width: 1.5,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Round ${c.roundNumber} needs fixing first',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: AppColors.rose,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  c.note(active: false) ?? 'Check stitch counts in this round.',
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.4,
                    fontWeight: FontWeight.w600,
                    color: Pond.darkGreen.withValues(alpha: 0.72),
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: () {
                    setState(() => _tab = 0);
                    _select(bad);
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: Pond.darkGreen,
                    foregroundColor: Pond.beige,
                    shape: const StadiumBorder(),
                  ),
                  child: Text('Go to Round ${c.roundNumber}'),
                ),
              ],
            ),
          ),
        ],
      );
    }

    PatternReport? report;
    String? err;
    try {
      report = buildReport(p, (_) => null);
    } on InvalidPatternException catch (e) {
      err = e.message;
    }

    if (err != null || report == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(err ?? 'Could not calculate materials.'),
        ),
      );
    }

    final yarn = report.yarn;
    final dims = report.dimensions;
    final yarnText = yarn == null
        ? '—'
        : yarn.minMetres == yarn.maxMetres
            ? '${yarn.metres.toStringAsFixed(1)} m'
            : '${yarn.minMetres.toStringAsFixed(1)}–${yarn.maxMetres.toStringAsFixed(1)} m';

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        // Dark-green Yarn Estimate Hero Card
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Pond.darkGreen,
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Estimated yarn',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Pond.beige.withValues(alpha: 0.7),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                yarnText,
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  color: Pond.beige,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${yarnLabel(p.yarnWeightCategory)} · ${hookLabel(p.hookSizeMm)} · ${report.totalStitches} stitches',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: Pond.beige.withValues(alpha: 0.78),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        // Specs Card
        Material(
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: cardEdge, width: 1.5),
          ),
          child: Column(
            children: [
              _MaterialStatRow(
                label: 'Finished width',
                value: dims == null
                    ? '—'
                    : '~${dims.widthCm.toStringAsFixed(1)} cm',
              ),
              Divider(
                height: 1,
                thickness: 1,
                indent: 16,
                endIndent: 16,
                color: Pond.darkGreen.withValues(alpha: 0.07),
              ),
              _MaterialStatRow(
                label: 'Finished height',
                value: dims == null
                    ? '—'
                    : '~${dims.heightCm.toStringAsFixed(1)} cm',
              ),
              Divider(
                height: 1,
                thickness: 1,
                indent: 16,
                endIndent: 16,
                color: Pond.darkGreen.withValues(alpha: 0.07),
              ),
              _MaterialStatRow(
                label: 'Rounds valid',
                value: '${p.rounds.length} / ${p.rounds.length}',
                valueColor: AppColors.moss,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _dismissibleRow(int i, RoundCheck check) {
    final round = _rounds[i];
    return Dismissible(
      key: ValueKey('dismiss-${round.id}'),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => _deleteRoundWithUndo(i),
      background: Container(
        padding: const EdgeInsets.only(right: 20),
        alignment: Alignment.centerRight,
        color: AppColors.roseSoft,
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Delete',
              style: TextStyle(
                color: AppColors.rose,
                fontWeight: FontWeight.w800,
              ),
            ),
            SizedBox(width: 6),
            Icon(Icons.delete_outline_rounded, color: AppColors.rose, size: 20),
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

  Future<void> _openRepeatControl() async {
    final round = _activeRound;
    if (round == null) return;
    final loose = [
      for (final b in round.blocks)
        if (b.groupId == null) b,
    ];
    if (loose.isEmpty) {
      _snack('Tap the stitches to repeat first (e.g. sc, inc), then tap ( ) ×.');
      return;
    }

    final suggested = _repeatPlan()?.times ?? 6;
    var times = suggested.clamp(2, 24);
    final preview = loose
        .map((b) => b.repeatCount == 1
            ? b.stitchType.abbreviation
            : '${b.repeatCount} ${b.stitchType.abbreviation}')
        .join(', ');

    final chosen = await showDialog<int>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          backgroundColor: Pond.paper,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(
            'Repeat stitches',
            style: headingStyle.copyWith(fontSize: 21),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: cardEdge, width: 1.4),
                ),
                child: Text(
                  '($preview) × $times',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: Pond.darkGreen,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton.outlined(
                    onPressed: times > 2 ? () => setLocal(() => times--) : null,
                    icon: const Icon(Icons.remove_rounded),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: Text(
                      '× $times',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: Pond.darkGreen,
                      ),
                    ),
                  ),
                  IconButton.outlined(
                    onPressed: times < 36 ? () => setLocal(() => times++) : null,
                    icon: const Icon(Icons.add_rounded),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              style: TextButton.styleFrom(foregroundColor: Pond.darkGreen),
              child: const Text(
                'Cancel',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(times),
              style: FilledButton.styleFrom(
                backgroundColor: Pond.darkGreen,
                foregroundColor: Pond.beige,
                shape: const StadiumBorder(),
              ),
              child: const Text(
                'Apply',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
    if (chosen == null || !mounted) return;
    _change(() {
      final gid = _newId();
      round.groups[gid] = RepeatGroup(id: gid, repeatCount: chosen);
      for (final b in loose) {
        b.groupId = gid;
      }
    });
  }

  Widget _keypad(RoundCheck check, bool ukTerms) {
    final round = _activeRound!;
    return StitchKeypad(
      check: check,
      roundIsEmpty: round.blocks.isEmpty,
      useUkTerms: ukTerms,
      types: _types,
      shortcuts: round.blocks.isEmpty ? _shortcuts() : const [],
      onStitch: _tapStitch,
      onStitchHold: _askHowMany,
      onRemoveLast: _removeLast,
      onRepeat: _openRepeatControl,
      onType: () => _typeRound(_active),
    );
  }
}

class _HeaderTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _HeaderTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 7),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? Pond.beige : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
              color: selected
                  ? Pond.darkGreen
                  : Pond.beige.withValues(alpha: 0.78),
            ),
          ),
        ),
      ),
    );
  }
}

class _MaterialStatRow extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;

  const _MaterialStatRow({
    required this.label,
    required this.value,
    this.valueColor = Pond.teal,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: Pond.darkGreen,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w900,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }
}
