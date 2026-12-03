// Stitch abbreviation in a coloured pill: neutral for plain stitches,
// moss for increases, lilac for decreases.

import 'package:flutter/material.dart';
import '../models/pattern_models.dart';
import '../theme.dart';

class StitchBadge extends StatelessWidget {
  final StitchType type;
  const StitchBadge({super.key, required this.type});

  @override
  Widget build(BuildContext context) {
    final colors = stitchColors(type.consumes, type.produces);
    // Fixed size, so it never stretches to fill a list row.
    return Container(
      width: 52,
      height: 32,
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(8),
      ),
      alignment: Alignment.center,
      child: Text(
        type.abbreviation,
        maxLines: 1,
        style: TextStyle(fontWeight: FontWeight.w700, color: colors.foreground),
      ),
    );
  }
}

/// Pick one stitch type from chips.
class StitchChooser extends StatelessWidget {
  final List<StitchType> types;
  final StitchType? selected;
  final ValueChanged<StitchType> onSelected;

  const StitchChooser({
    super.key,
    required this.types,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final current = selected;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final t in types)
              ChoiceChip(
                label: Text(t.abbreviation),
                tooltip: t.name,
                selected: current?.id == t.id,
                onSelected: (_) => onSelected(t),
              ),
          ],
        ),
        if (current != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              current.name,
              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
          ),
      ],
    );
  }
}
