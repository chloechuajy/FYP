// The keypad at the bottom of the builder: where you are in the round,
// shortcuts for an empty round, one key per stitch, and the finishing buttons.

import 'package:flutter/material.dart';

import '../../builder/round_check.dart';
import '../../models/pattern_models.dart';
import '../../theme.dart';

const _keysPerRow = 4;

/// A one-tap way to fill an empty round, e.g. "Grow to 24".
class KeypadShortcut {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const KeypadShortcut(this.icon, this.label, this.onTap);
}

class StitchKeypad extends StatelessWidget {
  final RoundCheck check;
  final bool roundIsEmpty;
  final List<StitchType> types;
  final List<KeypadShortcut> shortcuts;

  /// "Repeat ×n" when the loose stitches at the end are one repeat.
  final int? repeatTimes;

  /// "Fill with n sc" when stitches are left; null hides it.
  final String? fillLabel;

  final void Function(StitchType) onStitch;
  final void Function(StitchType) onStitchHold;
  final VoidCallback onRemoveLast;
  final VoidCallback onRepeat;
  final VoidCallback onFill;
  final VoidCallback onNextRound;
  final VoidCallback onType;

  const StitchKeypad({
    super.key,
    required this.check,
    required this.roundIsEmpty,
    required this.types,
    required this.shortcuts,
    required this.repeatTimes,
    required this.fillLabel,
    required this.onStitch,
    required this.onStitchHold,
    required this.onRemoveLast,
    required this.onRepeat,
    required this.onFill,
    required this.onNextRound,
    required this.onType,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final prev = check.previous;

    final statusColor = switch (check.state) {
      RoundState.ok => AppColors.moss,
      RoundState.over => scheme.error,
      _ => AppColors.ink,
    };

    final keyRows = <List<StitchType>>[
      for (var i = 0; i < types.length; i += _keysPerRow)
        types.sublist(i, i + _keysPerRow < types.length ? i + _keysPerRow : types.length),
    ];

    return _KeypadPanel(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Where you are.
          Row(
            children: [
              Text('Round ${check.roundNumber}', style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(width: 10),
              if (check.state == RoundState.ok) const Icon(Icons.check_circle, size: 18, color: AppColors.moss),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  check.progress,
                  textAlign: TextAlign.right,
                  style: text.bodyMedium?.copyWith(color: statusColor, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: 'Type this round',
                visualDensity: VisualDensity.compact,
                color: AppColors.moss,
                onPressed: onType,
                icon: const Icon(Icons.keyboard_outlined),
              ),
            ],
          ),
          if (prev != null) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: prev == 0 ? 0 : (check.used / prev).clamp(0.0, 1.0),
                minHeight: 6,
                backgroundColor: AppColors.plainSoft,
                color: check.state == RoundState.over ? scheme.error : AppColors.moss,
              ),
            ),
          ],

          if (roundIsEmpty && shortcuts.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                for (final s in shortcuts)
                  ActionChip(avatar: Icon(s.icon, size: 18), label: Text(s.label), onPressed: s.onTap),
              ],
            ),
          ],

          const SizedBox(height: 12),
          for (final row in keyRows)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  for (final t in row) _StitchKey(type: t, onTap: () => onStitch(t), onHold: () => onStitchHold(t)),
                  // Keep keys the same width on a short last row.
                  for (var i = row.length; i < _keysPerRow; i++) const Expanded(child: SizedBox()),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              'Hold a stitch to add several. ⌨ types a whole round.',
              textAlign: TextAlign.center,
              style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),

          const SizedBox(height: 8),
          Row(
            children: [
              IconButton.outlined(
                tooltip: 'Remove last stitch',
                onPressed: roundIsEmpty ? null : onRemoveLast,
                icon: const Icon(Icons.backspace_outlined),
              ),
              const SizedBox(width: 8),
              if (repeatTimes != null)
                Expanded(
                  child: FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.lilacSoft,
                      foregroundColor: AppColors.lilac,
                      minimumSize: const Size(0, 46),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    onPressed: onRepeat,
                    icon: const Icon(Icons.repeat),
                    label: Text('Repeat ×$repeatTimes', maxLines: 1),
                  ),
                )
              else if (fillLabel != null)
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 46),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    onPressed: onFill,
                    child: Text(fillLabel!, maxLines: 1),
                  ),
                )
              else
                const Spacer(),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 46),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  onPressed: roundIsEmpty ? null : onNextRound,
                  child: const Text('Next round', maxLines: 1),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Shown before there are any rounds.
class StartKeypad extends StatelessWidget {
  final VoidCallback? onMagicRing;
  final VoidCallback onEmpty;
  final VoidCallback onType;
  const StartKeypad({super.key, required this.onMagicRing, required this.onEmpty, required this.onType});

  @override
  Widget build(BuildContext context) {
    return _KeypadPanel(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton.icon(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: onMagicRing,
            icon: const Icon(Icons.radio_button_unchecked),
            label: const Text('Magic ring with 6 sc'),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextButton(onPressed: onEmpty, child: const Text('Make my own first round')),
              TextButton.icon(
                onPressed: onType,
                icon: const Icon(Icons.keyboard_outlined, size: 18),
                label: const Text('Type it'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _KeypadPanel extends StatelessWidget {
  final Widget child;
  const _KeypadPanel({required this.child});

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    elevation: 12,
    shadowColor: Colors.black26,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    child: SafeArea(
      top: false,
      child: Padding(padding: const EdgeInsets.fromLTRB(14, 14, 14, 10), child: child),
    ),
  );
}

class _StitchKey extends StatelessWidget {
  final StitchType type;
  final VoidCallback onTap;
  final VoidCallback onHold;
  const _StitchKey({required this.type, required this.onTap, required this.onHold});

  @override
  Widget build(BuildContext context) {
    final colors = stitchColors(type.consumes, type.produces);
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Material(
          color: colors.background,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            onLongPress: onHold,
            child: SizedBox(
              height: 52,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    type.abbreviation,
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: colors.foreground),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    stitchShortNames[type.abbreviation] ?? type.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 10.5, color: colors.foreground),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
