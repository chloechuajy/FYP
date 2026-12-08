// Bottom sheets used by the builder: round options, editing one piece of a
// round, typing a whole round, and the written pattern.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../builder/round_check.dart';
import '../../builder/round_runs.dart';
import '../../builder/round_text.dart';
import '../../models/pattern_models.dart';
import '../../theme.dart';
import '../count_stepper.dart';

Future<T?> _sheet<T>(BuildContext context, WidgetBuilder builder, {bool tall = false}) => showModalBottomSheet<T>(
  context: context,
  showDragHandle: true,
  isScrollControlled: tall,
  backgroundColor: AppColors.linen,
  builder: builder,
);

// ---------------------------------------------------------------- round options

sealed class RoundAction {}

class DuplicateRound extends RoundAction {
  final int copies;
  DuplicateRound(this.copies);
}

class TypeRound extends RoundAction {}

class ClearRound extends RoundAction {}

class DeleteRound extends RoundAction {}

Future<RoundAction?> showRoundActions(BuildContext context, PatternRound round) {
  var copies = 1;
  return _sheet<RoundAction>(
    context,
    (sheetContext) => StatefulBuilder(
      builder: (sheetContext, setSheet) {
        final text = Theme.of(sheetContext).textTheme;
        final scheme = Theme.of(sheetContext).colorScheme;
        void pick(RoundAction a) => Navigator.of(sheetContext).pop(a);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Round ${round.roundNumber}', style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                if (round.blocks.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(writtenRound(round), style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
                  ),
                const SizedBox(height: 16),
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
                            child: Text(
                              'Repeat this round',
                              style: text.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                            ),
                          ),
                          CountStepper(value: copies, onChanged: (v) => setSheet(() => copies = v)),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.only(left: 36, top: 2, bottom: 10),
                        child: Text(
                          'Adds $copies ${copies == 1 ? 'copy' : 'copies'} straight after round ${round.roundNumber}.',
                          style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                      ),
                      FilledButton(
                        onPressed: round.blocks.isEmpty ? null : () => pick(DuplicateRound(copies)),
                        child: Text(copies == 1 ? 'Add 1 copy' : 'Add $copies copies'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                  leading: const Icon(Icons.keyboard_outlined),
                  title: const Text('Type this round'),
                  subtitle: const Text('e.g. (2 sc, inc) x6'),
                  onTap: () => pick(TypeRound()),
                ),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                  leading: const Icon(Icons.backspace_outlined),
                  title: const Text('Clear stitches'),
                  subtitle: const Text('Keep the round, remove what is in it'),
                  onTap: () => pick(ClearRound()),
                ),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                  leading: Icon(Icons.delete_outline, color: scheme.error),
                  title: Text('Delete round', style: TextStyle(color: scheme.error)),
                  subtitle: const Text('You can also swipe a round to the left'),
                  onTap: () => pick(DeleteRound()),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

// ---------------------------------------------------------------- one piece

/// Edit how many of a stitch (or how many times a repeat) in place.
/// [onCount] applies each change straight away; returns true if the piece
/// should be removed.
Future<bool?> showEditPiece(
  BuildContext context, {
  required PatternRound round,
  required RoundPiece piece,
  required void Function(int) onCount,
}) {
  return _sheet<bool>(
    context,
    (sheetContext) => StatefulBuilder(
      builder: (sheetContext, setSheet) {
        final text = Theme.of(sheetContext).textTheme;
        final group = piece.isRepeat ? round.groups[piece.groupId] : null;
        final block = piece.isRepeat ? null : piece.blocks.single;
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(pieceText(round, piece), style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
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
                      onCount(v);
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
                  onPressed: () => Navigator.of(sheetContext).pop(true),
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}

// ---------------------------------------------------------------- typing a round

/// Type a whole round, e.g. "(2 sc, inc) x6". Shows what it reads as, the
/// stitch count against the round before, and any mistake, as you type.
Future<ParsedRound?> showTypeRound(
  BuildContext context, {
  required int roundNumber,
  required int? previous,
  required String initial,
  required List<StitchType> types,
  required String Function() newId,
}) {
  return _sheet<ParsedRound>(context, tall: true, (sheetContext) {
    return _TypeRoundSheet(roundNumber: roundNumber, previous: previous, initial: initial, types: types, newId: newId);
  });
}

class _TypeRoundSheet extends StatefulWidget {
  final int roundNumber;
  final int? previous;
  final String initial;
  final List<StitchType> types;
  final String Function() newId;

  const _TypeRoundSheet({
    required this.roundNumber,
    required this.previous,
    required this.initial,
    required this.types,
    required this.newId,
  });

  @override
  State<_TypeRoundSheet> createState() => _TypeRoundSheetState();
}

class _TypeRoundSheetState extends State<_TypeRoundSheet> {
  late final _controller = TextEditingController(text: widget.initial.replaceAll('×', 'x'));
  ParsedRound? _parsed;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_reparse);
    _reparse();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _reparse() {
    final s = _controller.text;
    setState(() {
      if (s.trim().isEmpty) {
        _parsed = null;
        _error = null;
        return;
      }
      try {
        _parsed = parseRound(s, widget.types, widget.newId);
        _error = null;
      } on RoundParseException catch (e) {
        _parsed = null;
        _error = e.message;
      }
    });
  }

  /// Puts [snippet] at the cursor, with sensible spacing.
  void _insert(String snippet) {
    final value = _controller.value;
    final sel = value.selection;
    final start = sel.isValid ? sel.start : value.text.length;
    final end = sel.isValid ? sel.end : value.text.length;
    final before = value.text.substring(0, start);
    final needsSpace =
        before.isNotEmpty && !before.endsWith(' ') && !before.endsWith('(') && !RegExp(r'^[),x]').hasMatch(snippet);
    final insert = '${needsSpace ? ' ' : ''}$snippet';
    _controller.value = TextEditingValue(
      text: value.text.replaceRange(start, end, insert),
      selection: TextSelection.collapsed(offset: start + insert.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final p = _parsed;
    final prev = widget.previous;

    // How it compares with the round before.
    String? countLine;
    var countOk = true;
    if (p != null) {
      if (prev == null) {
        countLine = 'Makes ${p.produced} stitches in the magic ring.';
      } else if (p.consumed == prev) {
        countLine = 'Works into all $prev stitches and makes ${p.produced}.';
      } else {
        countOk = false;
        final d = (p.consumed - prev).abs();
        countLine = p.consumed > prev
            ? 'Works into ${p.consumed} stitches, but round ${widget.roundNumber - 1} only makes $prev ($d too many). '
                  'You can still use it and fix it later.'
            : 'Works into ${p.consumed} of the $prev stitches ($d left over). You can still use it and fix it later.';
      }
    }

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Type round ${widget.roundNumber}', style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
            prev == null
                ? 'Stitches into the magic ring, e.g. 6 sc.'
                : 'Round ${widget.roundNumber - 1} makes $prev stitches.',
            style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            autofocus: true,
            autocorrect: false,
            enableSuggestions: false,
            textCapitalization: TextCapitalization.none,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            decoration: InputDecoration(
              hintText: '(2 sc, inc) x6',
              filled: true,
              fillColor: Colors.white,
              border: const OutlineInputBorder(),
              suffixIcon: _controller.text.isEmpty
                  ? null
                  : IconButton(tooltip: 'Clear', icon: const Icon(Icons.close), onPressed: _controller.clear),
            ),
            onSubmitted: (_) {
              if (_parsed != null) Navigator.of(context).pop(_parsed);
            },
          ),
          const SizedBox(height: 8),

          // Phone keyboards hide brackets; these put them one tap away.
          // One scrolling row, so many stitch types don't push the result off screen.
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final chip in [
                  _SnippetChip('(', () => _insert('(')),
                  _SnippetChip(')', () => _insert(')')),
                  _SnippetChip('x6', () => _insert('x6')),
                  _SnippetChip(',', () => _insert(', ')),
                  for (final t in widget.types) _SnippetChip(t.abbreviation, () => _insert(t.abbreviation)),
                ])
                  Padding(padding: const EdgeInsets.only(right: 6), child: chip),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Live result.
          AnimatedSize(
            duration: const Duration(milliseconds: 150),
            alignment: Alignment.topCenter,
            child: _error != null
                ? _Feedback(icon: Icons.error_outline, color: scheme.error, title: 'Not quite', body: _error!)
                : p != null
                ? _Feedback(
                    icon: countOk ? Icons.check_circle_outline : Icons.warning_amber_rounded,
                    color: countOk ? AppColors.moss : const Color(0xFF9A6200),
                    title: writtenRound(PatternRound(id: '', roundNumber: 0, blocks: p.blocks, groups: p.groups)),
                    body: countLine!,
                  )
                : const SizedBox(height: 0),
          ),
          const SizedBox(height: 14),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            onPressed: p == null ? null : () => Navigator.of(context).pop(p),
            child: const Text('Use this round'),
          ),
        ],
      ),
    );
  }
}

class _SnippetChip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _SnippetChip(this.label, this.onTap);

  @override
  Widget build(BuildContext context) => ActionChip(
    visualDensity: VisualDensity.compact,
    label: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
    onPressed: onTap,
  );
}

class _Feedback extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String body;
  const _Feedback({required this.icon, required this.color, required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700, color: color),
                ),
                const SizedBox(height: 2),
                Text(body, style: text.bodyMedium?.copyWith(height: 1.35)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- written pattern

/// The whole pattern as text, identical rounds folded ("R5–R9: 30 sc (30)").
/// Tapping a line returns that round's index so the builder can jump to it.
Future<int?> showWrittenPattern(BuildContext context, CrochetPattern pattern) {
  final rounds = pattern.rounds;
  final checks = checkRounds(rounds);
  final runs = runsOf(rounds, checks, active: -1);
  final lines = [for (final r in runs) writtenRunLine(rounds[r.first], rounds[r.last])];

  return _sheet<int>(context, tall: true, (sheetContext) {
    final text = Theme.of(sheetContext).textTheme;
    final scheme = Theme.of(sheetContext).colorScheme;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (_, scroll) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text('Written pattern', style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                ),
                TextButton.icon(
                  icon: const Icon(Icons.copy, size: 18),
                  label: const Text('Copy'),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: '${pattern.name}\n\n${lines.join('\n')}'));
                    if (!sheetContext.mounted) return;
                    ScaffoldMessenger.of(sheetContext)
                        .showSnackBar(const SnackBar(content: Text('Pattern copied.'), duration: Duration(seconds: 2)));
                  },
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              controller: scroll,
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
              itemCount: runs.length,
              itemBuilder: (_, i) {
                final run = runs[i];
                final problem = !checks[run.first].isFine;
                return ListTile(
                  dense: true,
                  title: Text(
                    lines[i],
                    style: text.bodyLarge?.copyWith(
                      fontFamily: 'monospace',
                      color: problem ? scheme.error : AppColors.ink,
                      fontWeight: problem ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                  trailing: problem ? Icon(Icons.error_outline, color: scheme.error, size: 20) : null,
                  onTap: () => Navigator.of(sheetContext).pop(run.first),
                );
              },
            ),
          ),
        ],
      ),
    );
  });
}
