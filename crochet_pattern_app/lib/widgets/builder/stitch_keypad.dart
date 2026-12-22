// Uniform floating stitch keyboard for the Step Builder (Variation C):
// all stitches visible at once in uniform raised cream keys synced with
// US/UK terminology, explicit "( ) ×" repeat control, icon-only Type on left,
// and rose backspace on right.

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

String _displayStitchAbbr(String abbr, bool uk) {
  if (!uk) return abbr;
  return switch (abbr) {
    'sc' => 'dc',
    'hdc' => 'htr',
    'dc' => 'tr',
    'tr' => 'dtr',
    _ => abbr,
  };
}

class StitchKeypad extends StatelessWidget {
  final RoundCheck check;
  final bool roundIsEmpty;
  final bool useUkTerms;
  final List<StitchType> types;
  final List<KeypadShortcut> shortcuts;

  final void Function(StitchType) onStitch;
  final void Function(StitchType) onStitchHold;
  final VoidCallback onRemoveLast;
  final VoidCallback onRepeat;
  final VoidCallback onType;

  const StitchKeypad({
    super.key,
    required this.check,
    required this.roundIsEmpty,
    this.useUkTerms = false,
    required this.types,
    required this.shortcuts,
    required this.onStitch,
    required this.onStitchHold,
    required this.onRemoveLast,
    required this.onRepeat,
    required this.onType,
  });

  @override
  Widget build(BuildContext context) {
    final keyRows = <List<StitchType>>[
      for (var i = 0; i < types.length; i += _keysPerRow)
        types.sublist(
          i,
          i + _keysPerRow < types.length ? i + _keysPerRow : types.length,
        ),
    ];

    return _FloatingKeypadCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // All stitches visible at once in uniform raised keys
          for (var r = 0; r < keyRows.length; r++) ...[
            if (r > 0) const SizedBox(height: 7),
            Row(
              children: [
                for (var c = 0; c < keyRows[r].length; c++) ...[
                  if (c > 0) const SizedBox(width: 7),
                  _UniformStitchKey(
                    label: _displayStitchAbbr(
                      keyRows[r][c].abbreviation,
                      useUkTerms,
                    ),
                    onTap: () => onStitch(keyRows[r][c]),
                    onHold: () => onStitchHold(keyRows[r][c]),
                  ),
                ],
                for (var i = keyRows[r].length; i < _keysPerRow; i++) ...[
                  const SizedBox(width: 7),
                  const Expanded(child: SizedBox()),
                ],
              ],
            ),
          ],

          const SizedBox(height: 9),

          // Bottom utility row: icon-only Type + explicit Repeat "( ) ×" on
          // left, and rose-tinted Backspace on right like a phone keyboard.
          Row(
            children: [
              Tooltip(
                message: 'Type this round',
                child: Material(
                  color: Pond.paper,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: const BorderSide(color: cardEdge, width: 1.2),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: onType,
                    child: const SizedBox(
                      width: 44,
                      height: 38,
                      child: Icon(
                        Icons.keyboard_outlined,
                        size: 19,
                        color: Pond.darkGreen,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Tooltip(
                message: 'Repeat group',
                child: Material(
                  color: Pond.beige,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(
                      color: Pond.moss.withValues(alpha: 0.4),
                      width: 1.2,
                    ),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: onRepeat,
                    child: const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      child: Text(
                        '( ) ×',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          color: Pond.darkGreen,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const Spacer(),
              Tooltip(
                message: 'Remove last stitch',
                child: Material(
                  color: roundIsEmpty ? Pond.paper : AppColors.roseSoft,
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: roundIsEmpty ? null : onRemoveLast,
                    child: SizedBox(
                      width: 52,
                      height: 38,
                      child: Icon(
                        Icons.backspace_outlined,
                        size: 19,
                        color: roundIsEmpty
                            ? Pond.darkGreen.withValues(alpha: 0.25)
                            : AppColors.rose,
                      ),
                    ),
                  ),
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
  const StartKeypad({
    super.key,
    required this.onMagicRing,
    required this.onEmpty,
    required this.onType,
  });

  @override
  Widget build(BuildContext context) {
    return _FloatingKeypadCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: Pond.darkGreen,
              foregroundColor: Pond.beige,
              minimumSize: const Size.fromHeight(48),
              shape: const StadiumBorder(),
              textStyle: const TextStyle(
                fontFamily: bodyFont,
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            onPressed: onMagicRing,
            icon: const Icon(Icons.radio_button_unchecked_rounded, size: 18),
            label: const Text('Magic ring with 6 sc'),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextButton(
                onPressed: onEmpty,
                style: TextButton.styleFrom(foregroundColor: Pond.darkGreen),
                child: const Text(
                  'Make my own first round',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                tooltip: 'Type this round',
                onPressed: onType,
                color: Pond.teal,
                icon: const Icon(Icons.keyboard_outlined, size: 20),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FloatingKeypadCard extends StatelessWidget {
  final Widget child;
  const _FloatingKeypadCard({required this.child});

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Center(
      heightFactor: 1.0,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: Pond.darkGreen.withValues(alpha: 0.1),
                width: 1.4,
              ),
              boxShadow: [
                BoxShadow(
                  color: Pond.darkGreen.withValues(alpha: 0.1),
                  blurRadius: 20,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: child,
          ),
        ),
      ),
    ),
  );
}

class _UniformStitchKey extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final VoidCallback onHold;

  const _UniformStitchKey({
    required this.label,
    required this.onTap,
    required this.onHold,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Pond.paper,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Pond.darkGreen.withValues(alpha: 0.14),
              offset: const Offset(0, 2),
              blurRadius: 0,
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            onLongPress: onHold,
            child: SizedBox(
              height: 42,
              child: Center(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w900,
                    color: Pond.darkGreen,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
