// Clean text-based crochet rounds for the Step Builder (no confusing bubbles,
// no side bars) + folded runs of identical rounds.

import 'package:flutter/material.dart';

import '../../builder/round_check.dart';
import '../../builder/round_text.dart';
import '../../data/app_settings.dart';
import '../../models/pattern_models.dart';
import '../../theme.dart';

/// A one-tap fix shown under a round's note, e.g. "Add 3 sc".
class RoundFix {
  final String label;
  final VoidCallback onTap;
  const RoundFix(this.label, this.onTap);
}

String _applyUkTerms(String text, bool uk) {
  if (!uk) return text;
  return text
      .replaceAll(RegExp(r'\btr\b'), 'dtr')
      .replaceAll(RegExp(r'\bdc\b'), 'tr')
      .replaceAll(RegExp(r'\bhdc\b'), 'htr')
      .replaceAll(RegExp(r'\bsc\b'), 'dc');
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
    final note = check.note(active: isActive);
    final problem = check.isProblem(active: isActive);
    final uk = AppSettings.useUkTerms.value;

    final body = round.blocks.isEmpty
        ? (isFirst ? 'Magic ring — tap stitches below' : 'Tap stitches below…')
        : _applyUkTerms(
            isFirst ? '${writtenRound(round)} in MR' : writtenRound(round),
            uk,
          );

    return Material(
      color: isActive
          ? Pond.teal.withValues(alpha: 0.08)
          : Colors.transparent,
      child: InkWell(
        onTap: onSelect,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 11, 6, 11),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  SizedBox(
                    width: 30,
                    child: Text(
                      'R${round.roundNumber}',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: isActive ? FontWeight.w900 : FontWeight.w800,
                        color: problem
                            ? AppColors.rose
                            : isActive
                                ? Pond.teal
                                : Pond.darkGreen.withValues(alpha: 0.45),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      body,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight:
                            isActive ? FontWeight.w900 : FontWeight.w700,
                        color: round.blocks.isEmpty
                            ? Pond.darkGreen.withValues(alpha: 0.4)
                            : Pond.darkGreen,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '(${check.made})',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: problem
                          ? AppColors.rose
                          : isActive
                              ? Pond.teal
                              : Pond.darkGreen.withValues(alpha: 0.45),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Round options',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      Icons.more_horiz_rounded,
                      size: 19,
                      color: Pond.darkGreen.withValues(alpha: 0.4),
                    ),
                    onPressed: onOptions,
                  ),
                ],
              ),
              if (note != null && problem)
                Padding(
                  padding: const EdgeInsets.only(left: 36, top: 4, right: 10),
                  child: Text(
                    note,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.rose,
                      fontWeight: FontWeight.w700,
                      height: 1.35,
                    ),
                  ),
                ),
              if (fix != null)
                Padding(
                  padding: const EdgeInsets.only(left: 36, top: 6, right: 10),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        backgroundColor: AppColors.roseSoft,
                        foregroundColor: AppColors.rose,
                        shape: const StadiumBorder(),
                      ),
                      onPressed: fix!.onTap,
                      icon: const Icon(Icons.auto_fix_high_rounded, size: 15),
                      label: Text(
                        fix!.label,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Several identical, correct rounds shown as one clean text row.
/// Tapping opens the first of them for editing.
class FoldedRunRow extends StatelessWidget {
  final PatternRound first;
  final PatternRound last;
  final VoidCallback onTap;

  const FoldedRunRow({
    super.key,
    required this.first,
    required this.last,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final count = last.roundNumber - first.roundNumber + 1;
    final uk = AppSettings.useUkTerms.value;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 11, 16, 11),
          child: Row(
            children: [
              SizedBox(
                width: 44,
                child: Text(
                  'R${first.roundNumber}–${last.roundNumber}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: Pond.darkGreen.withValues(alpha: 0.48),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _applyUkTerms(writtenRound(first), uk),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: Pond.darkGreen,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      '$count rounds the same · tap to edit',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: Pond.darkGreen.withValues(alpha: 0.5),
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '(${first.stitchCount})',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: Pond.darkGreen.withValues(alpha: 0.45),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
