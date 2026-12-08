// One round in the builder list, and a folded run of identical rounds.

import 'package:flutter/material.dart';

import '../../builder/round_check.dart';
import '../../builder/round_text.dart';
import '../../models/pattern_models.dart';
import '../../theme.dart';

/// A one-tap fix shown under a round's note, e.g. "Add 3 sc".
class RoundFix {
  final String label;
  final VoidCallback onTap;
  const RoundFix(this.label, this.onTap);
}

class RoundRow extends StatelessWidget {
  final PatternRound round;
  final RoundCheck check;
  final bool isActive;
  final bool isFirst;
  final RoundFix? fix;
  final VoidCallback onSelect;
  final VoidCallback onOptions;
  final void Function(RoundPiece piece) onEditPiece;

  const RoundRow({
    super.key,
    required this.round,
    required this.check,
    required this.isActive,
    required this.isFirst,
    required this.onSelect,
    required this.onOptions,
    required this.onEditPiece,
    this.fix,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final note = check.note(active: isActive);
    final problem = check.isProblem(active: isActive);

    return _RowShell(
      number: '${round.roundNumber}',
      numberColor: problem ? scheme.error : AppColors.moss,
      highlighted: isActive,
      onTap: onSelect,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: round.blocks.isEmpty && !isFirst
                    ? Text('Empty', style: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant))
                    : Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          if (isFirst) const _MagicRingChip(),
                          for (final piece in piecesOf(round))
                            _PieceChip(label: pieceText(round, piece), piece: piece, onTap: () => onEditPiece(piece)),
                        ],
                      ),
              ),
              const SizedBox(width: 8),
              CountLabel(previous: check.previous, made: check.made, problem: problem),
              IconButton(tooltip: 'Round options', icon: const Icon(Icons.more_horiz), onPressed: onOptions),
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
                  height: 1.35,
                ),
              ),
            ),
          if (fix != null)
            Padding(
              padding: const EdgeInsets.only(top: 6, right: 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    backgroundColor: scheme.errorContainer,
                    foregroundColor: scheme.onErrorContainer,
                  ),
                  onPressed: fix!.onTap,
                  icon: const Icon(Icons.auto_fix_high, size: 18),
                  label: Text(fix!.label),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Several identical, correct rounds shown as one row: "Rounds 5–9 · 30 sc".
/// Tapping opens the first of them for editing.
class FoldedRunRow extends StatelessWidget {
  final PatternRound first;
  final PatternRound last;
  final VoidCallback onTap;

  const FoldedRunRow({super.key, required this.first, required this.last, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final count = last.roundNumber - first.roundNumber + 1;
    return _RowShell(
      number: '${first.roundNumber}–${last.roundNumber}',
      numberColor: AppColors.moss,
      highlighted: false,
      stacked: true,
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(writtenRound(first), style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(
                  '$count rounds the same · tap to edit',
                  style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          CountLabel(previous: null, made: first.stitchCount, problem: false),
          const SizedBox(width: 12),
        ],
      ),
    );
  }
}

/// "12 → 18" (stitches before → stitches made), or just "6" for round 1.
class CountLabel extends StatelessWidget {
  final int? previous;
  final int made;
  final bool problem;
  const CountLabel({super.key, required this.previous, required this.made, required this.problem});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text.rich(
          TextSpan(
            children: [
              if (previous != null)
                TextSpan(
                  text: '$previous → ',
                  style: TextStyle(color: scheme.onSurfaceVariant, fontWeight: FontWeight.w500),
                ),
              TextSpan(
                text: '$made',
                style: TextStyle(color: problem ? scheme.error : AppColors.ink, fontWeight: FontWeight.w800),
              ),
            ],
          ),
          style: const TextStyle(fontSize: 17),
        ),
        Text('stitches', style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
      ],
    );
  }
}

class _RowShell extends StatelessWidget {
  final String number;
  final Color numberColor;
  final bool highlighted;
  final bool stacked;
  final VoidCallback onTap;
  final Widget child;

  const _RowShell({
    required this.number,
    required this.numberColor,
    required this.highlighted,
    required this.onTap,
    required this.child,
    this.stacked = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final wide = number.length > 2;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: wide ? 46 : 34,
            margin: const EdgeInsets.only(top: 12, right: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(color: numberColor, borderRadius: BorderRadius.circular(17)),
            child: Text(
              wide ? number.replaceFirst('–', '\n') : number,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: wide ? 11 : 14, height: 1.1),
            ),
          ),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: highlighted ? AppColors.moss : scheme.outlineVariant,
                  width: highlighted ? 2 : 1,
                ),
                // Folded runs get a second edge peeking out below, like a stack.
                boxShadow: stacked ? [BoxShadow(color: scheme.outlineVariant, offset: const Offset(0, 3))] : null,
              ),
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: onTap,
                  child: Padding(padding: const EdgeInsets.fromLTRB(12, 10, 0, 10), child: child),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Round 1 always starts in a magic ring (the only start in scope).
class _MagicRingChip extends StatelessWidget {
  const _MagicRingChip();

  @override
  Widget build(BuildContext context) => Container(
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
        Flexible(
          child: Text(
            'Magic ring',
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.moss),
          ),
        ),
      ],
    ),
  );
}

class _PieceChip extends StatelessWidget {
  final String label;
  final RoundPiece piece;
  final VoidCallback onTap;
  const _PieceChip({required this.label, required this.piece, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final first = piece.blocks.first.stitchType;
    final colors = piece.isRepeat
        ? (background: AppColors.lilacSoft, foreground: AppColors.lilac)
        : stitchColors(first.consumes, first.produces);
    return Material(
      color: colors.background,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Text(
            label,
            style: TextStyle(fontWeight: FontWeight.w700, color: colors.foreground, fontSize: 15),
          ),
        ),
      ),
    );
  }
}
