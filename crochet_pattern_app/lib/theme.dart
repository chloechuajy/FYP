// App-wide look: cool linen background, moss green for actions,
// lilac reserved for repeat brackets and decreases.

import 'package:flutter/material.dart';

class AppColors {
  static const moss = Color(0xFF3E6B48); // primary actions, increases
  static const mossSoft = Color(0xFFDCE8DD);
  static const rose = Color(0xFFB0605A); // decreases, warnings (readable rose)
  static const roseSoft = Color(0xFFF5E1DE);
  static const lilac = Color(0xFF7D62A8); // repeat brackets
  static const lilacSoft = Color(0xFFEAE3F4);
  static const linen = Color(0xFFF6F6F3); // page background
  static const ink = Color(0xFF23262B);
  static const plainSoft = Color(0xFFE9EAE6); // plain stitches
}

/// The frogless palette (lily pond): from the brand board.
class Pond {
  static const darkGreen = Color(0xFF0A3323);
  static const moss = Color(0xFF839958);
  static const beige = Color(0xFFF7F4D5);
  static const rose = Color(0xFFD3968C);
  static const teal = Color(0xFF105666); // "midnight green", the yarn ball
  static const paper = Color(
    0xFFFAF8F2,
  ); // off-white page behind the intro and sign-in
}

/// Font families bundled in assets/fonts.
const bodyFont = 'Nunito';

/// Faint dark-green outline used on cards and fields.
const cardEdge = Color(0x260A3323);

/// Keeps the last two words of [text] on the same line, so a heading or
/// paragraph never ends with one word on its own (an "orphan").
/// Also keeps "× 6" and the like attached to what comes before.
String noOrphan(String text) {
  final kept = text.replaceAll(' ×', '\u00A0×').replaceAll('× ', '×\u00A0');
  final i = kept.lastIndexOf(' ');
  return i < 0 ? kept : '${kept.substring(0, i)}\u00A0${kept.substring(i + 1)}';
}

/// Big screen headings: the body font, extra bold.
const headingStyle = TextStyle(
  fontFamily: bodyFont,
  fontSize: 28,
  height: 1.2,
  fontWeight: FontWeight.w800,
  letterSpacing: -0.4,
  color: Pond.darkGreen,
);

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.moss,
    primary: AppColors.moss,
    surface: AppColors.linen,
  );
  return ThemeData(
    useMaterial3: true,
    fontFamily: bodyFont,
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
({Color background, Color foreground}) stitchColors(
  int consumes,
  int produces,
) {
  if (produces > consumes) {
    return (background: AppColors.mossSoft, foreground: AppColors.moss);
  }
  if (produces < consumes) {
    return (background: AppColors.roseSoft, foreground: AppColors.rose);
  }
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
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final local = d.toLocal();
  return '${local.day} ${months[local.month - 1]}';
}

/// Scrolling stops at the edges: no stretch or bounce.
class NoStretchScrollBehavior extends MaterialScrollBehavior {
  const NoStretchScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => child;

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const ClampingScrollPhysics();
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
