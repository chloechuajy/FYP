// Pattern builder, row-counter style.
// Pick a round, then tap stitches on the keypad at the bottom. The keypad
// shows how many stitches are left to work, offers "Repeat ×n" once you've
// tapped one repeat, and "Fill with n sc" to finish a round.

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/dummy_data.dart';
import '../data/pattern_repository.dart';
import '../models/pattern_models.dart';
import '../theme.dart';
import '../widgets/count_stepper.dart';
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
const _keysPerRow = 4; // keypad shows every stitch, in rows of 4

int _byPreferredOrder(StitchType a, StitchType b) {
  int rank(StitchType t) {
    final i = _preferredOrder.indexOf(t.abbreviation);
    return i == -1 ? 999 : i;
  }

  final byRank = rank(a).compareTo(rank(b));
  return byRank != 0 ? byRank : a.abbreviation.compareTo(b.abbreviation);
}

/// A piece of a round: one loose block, or a whole repeat group.
class _Item {
  final String? groupId;
  final List<StitchBlock> blocks;
  _Item(this.groupId, this.blocks);
}

List<_Item> _itemsOf(PatternRound round) {
  final out = <_Item>[];
  for (final b in round.blocks) {
    final gid = b.groupId;
    if (gid != null && out.isNotEmpty && out.last.groupId == gid) {
      out.last.blocks.add(b);
    } else {
      out.add(_Item(gid, [b]));
    }
  }
  return out;
}

String _partText(StitchBlock b) =>
    b.repeatCount == 1 ? b.stitchType.abbreviation : '${b.repeatCount} ${b.stitchType.abbreviation}';

String _itemText(PatternRound round, _Item item) {
  if (item.groupId == null) return _partText(item.blocks.single);
  final times = round.groups[item.groupId]?.repeatCount ?? 1;
  return '(${item.blocks.map(_partText).join(', ')}) × $times';
}

/// The round as a crocheter would write it, e.g. "(2 sc, inc) × 6".
String writtenRound(PatternRound round) =>
    _itemsOf(round).map((item) => _itemText(round, item)).join(', ');

PatternRound _copyRound(PatternRound r) => PatternRound(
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

class _StepBuilderScreenState extends State<StepBuilderScreen> {
  final _repository = PatternRepository();
  final _scroll = ScrollController();
  final _history = <List<PatternRound>>[];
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
      final fetched = [for (final r in rows) StitchType.fromMap(r)]..sort(_byPreferredOrder);
      if (!mounted || fetched.isEmpty) return;
      setState(() {
        _types = fetched;
        _typesFromServer = true;
        final p = _pattern;
        if (p != null) _useServerTypes(p);
      });
    } catch (e) {
      if (!mounted) return;
      _snack('Could not load stitch types, using the built-in list.');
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

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), duration: const Duration(seconds: 2)));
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
  int? _previousCount(int index) => index <= 0 ? null : _rounds[index - 1].stitchCount;

  StitchBlock _block(StitchType t, int count, [String? groupId]) => StitchBlock(
        id: _newId(),
        stitchType: t,
        repeatCount: count,
        sequenceOrder: 0,
        groupId: groupId,
      );

  /// Saves a copy for Undo. Call before every change.
  void _remember() {
    _history.add([for (final r in _rounds) _copyRound(r)]);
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

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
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

    final repeatUses = repeat.fold<int>(0, (s, b) => s + b.repeatCount * b.stitchType.consumes);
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
      _rounds.add(PatternRound(id: _newId(), roundNumber: 1, joinType: 'spiral', blocks: [_block(sc, 6)]));
      _active = 0;
    });
  }

  void _startEmpty() {
    _change(() {
      _rounds.add(PatternRound(id: _newId(), roundNumber: 1, joinType: 'spiral', blocks: []));
      _active = 0;
    });
  }

  void _nextRound() {
    _change(() {
      _rounds.add(PatternRound(id: _newId(), roundNumber: 0, joinType: 'spiral', blocks: []));
      _active = _rounds.length - 1;
    });
    _scrollToEnd();
  }

  void _tapStitch(StitchType t, [int count = 1]) {
    final round = _activeRound;
    if (round == null) return;
    _change(() {
      final last = round.blocks.isEmpty ? null : round.blocks.last;
      if (last != null && last.groupId == null && last.stitchType.id == t.id) {
        last.repeatCount += count;
      } else {
        round.blocks.add(_block(t, count));
      }
    });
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
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(int.tryParse(controller.text.trim())),
            child: const Text('Add'),
          ),
        ],
      ),
    );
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

  void _fillWith(StitchType t, int count) => _tapStitch(t, count);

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

  void _clearRound(int index) => _change(() {
        _rounds[index].blocks.clear();
        _rounds[index].groups.clear();
        _active = index;
      });

  /// Fills an empty round: grow by 6, keep the count, or shrink by 6.
  void _preset(int change) {
    final round = _activeRound;
    final prev = _previousCount(_active);
    final sc = _type('sc'), inc = _type('inc'), dec = _type('dec');
    if (round == null || prev == null || sc == null) return;

    if (change == 0) {
      _change(() => round.blocks.add(_block(sc, prev)));
      return;
    }
    final shaping = change > 0 ? inc : dec;
    if (shaping == null) return;
    // (k sc, inc) × 6 adds 6; (k sc, dec) × 6 removes 6.
    final between = change > 0 ? prev ~/ 6 - 1 : prev ~/ 6 - 2;
    _change(() {
      final gid = _newId();
      round.groups[gid] = RepeatGroup(id: gid, repeatCount: 6);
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

  void _deleteRound(int index) => _change(() {
        _rounds.removeAt(index);
        if (_active >= index && _active > 0) _active--;
      });

  void _deleteRoundWithUndo(int index) {
    _deleteRound(index);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('Round ${index + 1} deleted.'),
        action: SnackBarAction(label: 'Undo', onPressed: _undo),
      ));
  }

  PatternRound _copyWithNewIds(PatternRound source) {
    final groupIds = <String, String>{};
    final copy = PatternRound(id: _newId(), roundNumber: 0, joinType: source.joinType, blocks: []);
    for (final g in source.groups.values) {
      final id = _newId();
      groupIds[g.id] = id;
      copy.groups[id] = RepeatGroup(id: id, repeatCount: g.repeatCount);
    }
    for (final b in source.blocks) {
      copy.blocks.add(_block(b.stitchType, b.repeatCount, b.groupId == null ? null : groupIds[b.groupId]));
    }
    return copy;
  }

  /// Adds [copies] identical rounds straight after round [index].
  void _duplicateRound(int index, int copies) {
    final source = _rounds[index];
    _change(() {
      for (var i = 0; i < copies; i++) {
        _rounds.insert(index + 1 + i, _copyWithNewIds(source));
      }
      _active = index + copies;
    });
    if (copies > 1) _snack('Added $copies more rounds like round ${index + 1}.');
  }

  /// Round options as a bottom sheet: duplicate (with how many), clear, delete.
  Future<void> _roundActions(int index) async {
    final round = _rounds[index];
    var copies = 1;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.linen,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) {
          final text = Theme.of(sheetContext).textTheme;
          final scheme = Theme.of(sheetContext).colorScheme;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Round ${round.roundNumber}',
                      style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                  if (round.blocks.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(writtenRound(round),
                          style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
                    ),
                  const SizedBox(height: 16),

                  // Duplicate, with how many copies right here.
                  Container(
                    padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: scheme.outlineVariant),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.copy_all_outlined, color: AppColors.moss),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text('Repeat this round',
                                  style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                            ),
                            CountStepper(value: copies, onChanged: (v) => setSheet(() => copies = v)),
                          ],
                        ),
                        Padding(
                          padding: const EdgeInsets.only(left: 36, top: 2, bottom: 10),
                          child: Text(
                            copies == 1
                                ? 'Adds 1 copy straight after round ${round.roundNumber}.'
                                : 'Adds $copies copies straight after round ${round.roundNumber}.',
                            style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                        ),
                        FilledButton(
                          onPressed: round.blocks.isEmpty
                              ? null
                              : () {
                                  Navigator.of(sheetContext).pop();
                                  _duplicateRound(index, copies);
                                },
                          child: Text(copies == 1 ? 'Add 1 copy' : 'Add $copies copies'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                    leading: const Icon(Icons.backspace_outlined),
                    title: const Text('Clear stitches'),
                    subtitle: const Text('Keep the round, remove what is in it'),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      _clearRound(index);
                    },
                  ),
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                    leading: Icon(Icons.delete_outline, color: scheme.error),
                    title: Text('Delete round', style: TextStyle(color: scheme.error)),
                    subtitle: const Text('You can also swipe a round to the left'),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      _deleteRoundWithUndo(index);
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }


  Future<void> _save() async {
    final p = _pattern!;
    if (!_typesFromServer) {
      _snack('Stitch types have not loaded from the database yet, so this cannot be saved.');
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

  void _openReport() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ResultsScreen(pattern: _pattern!)),
    );
  }

  // ------------------------------------------------------------ editing one piece

  Future<void> _editItem(PatternRound round, _Item item) async {
    final gid = item.groupId;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: AppColors.linen,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheet) {
          final text = Theme.of(sheetContext).textTheme;
          final group = gid == null ? null : round.groups[gid];
          final block = gid == null ? item.blocks.single : null;

          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_itemText(round, item), style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                if (block != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(block.stitchType.name, style: text.bodyMedium),
                  ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Text(group != null ? 'Times' : 'How many', style: text.bodyLarge),
                    const Spacer(),
                    CountStepper(
                      value: group?.repeatCount ?? block!.repeatCount,
                      onChanged: (v) {
                        _change(() {
                          if (group != null) {
                            group.repeatCount = v;
                          } else {
                            block!.repeatCount = v;
                          }
                        });
                        setSheet(() {});
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Theme.of(sheetContext).colorScheme.error,
                      minimumSize: const Size.fromHeight(46),
                    ),
                    icon: const Icon(Icons.delete_outline),
                    label: Text(group != null ? 'Remove this repeat' : 'Remove these stitches'),
                    onPressed: () {
                      Navigator.of(sheetContext).pop();
                      _change(() {
                        round.blocks.removeWhere((b) => item.blocks.contains(b));
                        if (gid != null) round.groups.remove(gid);
                      });
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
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
              : Padding(padding: const EdgeInsets.all(24), child: Text(_loadError!)),
        ),
      );
    }

    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.linen,
        title: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
            Text('${yarnLabel(p.yarnWeightCategory)}, ${hookLabel(p.hookSizeMm)}', style: text.bodySmall),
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
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.save_outlined),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton.tonal(
              onPressed: p.rounds.isEmpty ? null : _openReport,
              child: const Text('Check'),
            ),
          ),
        ],
      ),
      body: p.rounds.isEmpty
          ? _emptyState()
          : ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              children: [
                for (var i = 0; i < p.rounds.length; i++)
                  Dismissible(
                    key: ValueKey(p.rounds[i].id),
                    direction: DismissDirection.endToStart,
                    onDismissed: (_) => _deleteRoundWithUndo(i),
                    background: Container(
                      margin: const EdgeInsets.only(bottom: 10, left: 44),
                      padding: const EdgeInsets.only(right: 20),
                      alignment: Alignment.centerRight,
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.errorContainer,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('Delete',
                              style: TextStyle(
                                  color: Theme.of(context).colorScheme.onErrorContainer,
                                  fontWeight: FontWeight.w600)),
                          const SizedBox(width: 8),
                          Icon(Icons.delete_outline, color: Theme.of(context).colorScheme.onErrorContainer),
                        ],
                      ),
                    ),
                    child: _roundRow(i),
                  ),
              ],
            ),
      bottomNavigationBar: _keypad(),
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
          style: text.bodyLarge?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant, height: 1.5),
        ),
      ),
    );
  }

  /// One round: number on the left; the written instruction, stitch count
  /// and a short note only when something needs attention.
  Widget _roundRow(int index) {
    final round = _rounds[index];
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final isActive = index == _active;
    final prev = _previousCount(index);
    final used = round.counts.consumed;

    // A note appears only when there is something to say.
    String? note;
    var problem = false;
    if (round.blocks.isEmpty) {
      note = isActive ? 'Tap stitches below to fill this round.' : 'This round is empty.';
      problem = !isActive;
    } else if (prev != null && used < prev) {
      note = '${prev - used} of $prev stitches not worked yet.';
      problem = !isActive;
    } else if (prev != null && used > prev) {
      note = 'Works ${used - prev} more stitches than round $index has.';
      problem = true;
    }
    final numberColor = problem ? scheme.error : AppColors.moss;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            margin: const EdgeInsets.only(top: 14, right: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: numberColor, shape: BoxShape.circle),
            child: Text('${round.roundNumber}',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          ),
          Expanded(
            child: Material(
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: isActive ? AppColors.moss : scheme.outlineVariant,
                  width: isActive ? 2 : 1,
                ),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => setState(() => _active = index),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 0, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: round.blocks.isEmpty && index != 0
                                ? Text('Empty',
                                    style: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant))
                                : Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: [
                                      if (index == 0) _magicRingChip(),
                                      for (final item in _itemsOf(round)) _pieceChip(round, item),
                                    ],
                                  ),
                          ),
                          const SizedBox(width: 8),
                          _countLabel(prev, round.stitchCount, problem),
                          IconButton(
                            tooltip: 'Round options',
                            icon: const Icon(Icons.more_horiz),
                            onPressed: () => _roundActions(index),
                          ),
                        ],
                      ),
                      if (note != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 8, right: 12),
                          child: Text(
                            note,
                            style: text.bodySmall?.copyWith(
                              color: problem ? scheme.error : scheme.onSurfaceVariant,
                              fontWeight: problem ? FontWeight.w600 : FontWeight.w400,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// "12 → 18" (stitches before → stitches made), or just "6" for round 1.
  Widget _countLabel(int? prev, int made, bool problem) {
    final scheme = Theme.of(context).colorScheme;
    final main = problem ? scheme.error : AppColors.ink;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text.rich(
          TextSpan(
            children: [
              if (prev != null)
                TextSpan(
                  text: '$prev → ',
                  style: TextStyle(color: scheme.onSurfaceVariant, fontWeight: FontWeight.w500),
                ),
              TextSpan(text: '$made', style: TextStyle(color: main, fontWeight: FontWeight.w800)),
            ],
          ),
          style: const TextStyle(fontSize: 17),
        ),
        Text('stitches', style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
      ],
    );
  }

  /// Round 1 always starts in a magic ring (the only start in scope).
  Widget _magicRingChip() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.moss),
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.radio_button_unchecked, size: 16, color: AppColors.moss),
            SizedBox(width: 6),
            Text('Magic ring', style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.moss)),
          ],
        ),
      );

  Widget _pieceChip(PatternRound round, _Item item) {
    final isRepeat = item.groupId != null;
    final first = item.blocks.first.stitchType;
    final colors = isRepeat
        ? (background: AppColors.lilacSoft, foreground: AppColors.lilac)
        : stitchColors(first.consumes, first.produces);
    return Material(
      color: colors.background,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => _editItem(round, item),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Text(
            _itemText(round, item),
            style: TextStyle(fontWeight: FontWeight.w700, color: colors.foreground, fontSize: 15),
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------ keypad

  Widget _keypad() {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: Colors.white,
      elevation: 12,
      shadowColor: Colors.black26,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
          child: _rounds.isEmpty ? _startButtons() : _keypadBody(scheme),
        ),
      ),
    );
  }

  Widget _startButtons() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          onPressed: _type('sc') == null ? null : _startWithRing,
          icon: const Icon(Icons.radio_button_unchecked),
          label: const Text('Magic ring with 6 sc'),
        ),
        const SizedBox(height: 8),
        TextButton(onPressed: _startEmpty, child: const Text('Make my own first round')),
      ],
    );
  }

  Widget _keypadBody(ColorScheme scheme) {
    final text = Theme.of(context).textTheme;
    final round = _activeRound!;
    final prev = _previousCount(_active);
    final used = round.counts.consumed;
    final left = prev == null ? 0 : prev - used;
    final plan = _repeatPlan();
    final sc = _type('sc');

    String status;
    Color statusColor = AppColors.ink;
    if (prev == null) {
      status = '${round.stitchCount} stitches in the magic ring';
    } else if (left > 0) {
      status = '$left of $prev stitches left to work';
    } else if (left == 0) {
      status = 'All $prev stitches worked';
      statusColor = AppColors.moss;
    } else {
      status = '${-left} too many: round $_active only has $prev';
      statusColor = scheme.error;
    }

    final keyRows = <List<StitchType>>[
      for (var i = 0; i < _types.length; i += _keysPerRow)
        _types.sublist(i, i + _keysPerRow < _types.length ? i + _keysPerRow : _types.length),
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Where you are.
        Row(
          children: [
            Text('Round ${round.roundNumber}', style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(width: 10),
            if (prev != null && left == 0) const Icon(Icons.check_circle, size: 18, color: AppColors.moss),
            const SizedBox(width: 4),
            Expanded(
              child: Text(status,
                  textAlign: TextAlign.right,
                  style: text.bodyMedium?.copyWith(color: statusColor, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
        if (prev != null) ...[
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (used / prev).clamp(0.0, 1.0),
              minHeight: 6,
              backgroundColor: AppColors.plainSoft,
              color: left < 0 ? scheme.error : AppColors.moss,
            ),
          ),
        ],

        // Shortcuts for an empty round.
        if (round.blocks.isEmpty && prev != null) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              if (prev >= 6 && prev % 6 == 0)
                _shortcut(Icons.trending_up, 'Grow to ${prev + 6}', () => _preset(6)),
              _shortcut(Icons.trending_flat, 'Keep $prev', () => _preset(0)),
              if (prev >= 12 && prev % 6 == 0)
                _shortcut(Icons.trending_down, 'Shrink to ${prev - 6}', () => _preset(-6)),
            ],
          ),
        ],

        // Stitch keys.
        const SizedBox(height: 12),
        for (final row in keyRows)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                for (final t in row) _stitchKey(t),
                // Keep keys the same width on a short last row.
                for (var i = row.length; i < _keysPerRow; i++) const Expanded(child: SizedBox()),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text('Tap a stitch to add one, hold to add several. ⌫ takes the last one off.',
              textAlign: TextAlign.center, style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
        ),

        // Finish the round.
        const SizedBox(height: 8),
        Row(
          children: [
            IconButton.outlined(
              tooltip: 'Remove last stitch',
              onPressed: round.blocks.isEmpty ? null : _removeLast,
              icon: const Icon(Icons.backspace_outlined),
            ),
            const SizedBox(width: 8),
            if (plan != null)
              Expanded(
                child: FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.lilacSoft,
                    foregroundColor: AppColors.lilac,
                    minimumSize: const Size.fromHeight(46),
                  ),
                  onPressed: _repeatToEnd,
                  icon: const Icon(Icons.repeat),
                  label: Text('Repeat ×${plan.times}'),
                ),
              )
            else if (left > 0 && sc != null)
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                  onPressed: () => _fillWith(sc, left),
                  child: Text('Fill with $left sc'),
                ),
              )
            else
              const Spacer(),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(46)),
                onPressed: round.blocks.isEmpty ? null : _nextRound,
                icon: const Icon(Icons.add),
                label: const Text('Next round'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _shortcut(IconData icon, String label, VoidCallback onTap) => ActionChip(
        avatar: Icon(icon, size: 18),
        label: Text(label),
        onPressed: onTap,
      );

  Widget _stitchKey(StitchType t) {
    final colors = stitchColors(t.consumes, t.produces);
    return _keyShell(
      background: colors.background,
      onTap: () => _tapStitch(t),
      onLongPress: () => _askHowMany(t),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(t.abbreviation,
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: colors.foreground)),
          const SizedBox(height: 2),
          Text(stitchShortNames[t.abbreviation] ?? t.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 10.5, color: colors.foreground)),
        ],
      ),
    );
  }

  Widget _keyShell({
    required Color background,
    required VoidCallback onTap,
    VoidCallback? onLongPress,
    required Widget child,
  }) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Material(
          color: background,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            onLongPress: onLongPress,
            child: SizedBox(height: 52, child: Center(child: child)),
          ),
        ),
      ),
    );
  }
}
