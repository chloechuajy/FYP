// App-wide look: cool linen background, moss green for actions,
// lilac reserved for repeat brackets and decreases.

import 'package:flutter/material.dart';

class AppColors {
  static const moss = Color(0xFF3E6B48); // primary actions, increases
  static const mossSoft = Color(0xFFDCE8DD);
  static const lilac = Color(0xFF7D62A8); // repeat brackets, decreases
  static const lilacSoft = Color(0xFFEAE3F4);
  static const linen = Color(0xFFF6F6F3); // page background
  static const ink = Color(0xFF23262B);
  static const plainSoft = Color(0xFFE9EAE6); // plain stitches
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.moss,
    primary: AppColors.moss,
    surface: AppColors.linen,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.linen,
    cardTheme: CardThemeData(
      elevation: 0,
      color: Colors.white,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
  );
}

/// Badge colours by what a stitch does to the count.
({Color background, Color foreground}) stitchColors(int consumes, int produces) {
  if (produces > consumes) return (background: AppColors.mossSoft, foreground: AppColors.moss);
  if (produces < consumes) return (background: AppColors.lilacSoft, foreground: AppColors.lilac);
  return (background: AppColors.plainSoft, foreground: AppColors.ink);
}

const yarnWeightLabels = <String, String>{
  'lace': 'Lace',
  'fingering': 'Fingering',
  'sport': 'Sport',
  'dk': 'DK',
  'worsted': 'Worsted',
  'bulky': 'Bulky',
  'super_bulky': 'Super bulky',
};

String yarnLabel(String? key) => yarnWeightLabels[key] ?? 'Yarn not set';

String hookLabel(double? mm) {
  if (mm == null) return 'hook not set';
  final text = mm == mm.roundToDouble() ? mm.toStringAsFixed(0) : mm.toString();
  return '$text mm hook';
}

String shortDate(DateTime? d) {
  if (d == null) return '';
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final local = d.toLocal();
  return '${local.day} ${months[local.month - 1]}';
}

/// Scrolling stops at the edges: no stretch or bounce.
class NoStretchScrollBehavior extends MaterialScrollBehavior {
  const NoStretchScrollBehavior();

  @override
  Widget buildOverscrollIndicator(BuildContext context, Widget child, ScrollableDetails details) =>
      child;

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) => const ClampingScrollPhysics();
}

/// Everyday names for the keypad.
const stitchShortNames = <String, String>{
  'sc': 'single',
  'inc': 'increase',
  'dec': 'decrease',
  'hdc': 'half double',
  'dc': 'double',
  'tr': 'treble',
  'sl st': 'slip',
  'ch': 'chain',
};
