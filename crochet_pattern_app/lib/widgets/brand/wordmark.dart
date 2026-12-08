// The hand-lettered "frogless" name (assets/images/frogless_wordmark.png),
// in dark green on a transparent background.

import 'package:flutter/material.dart';

class Wordmark extends StatelessWidget {
  final double width;
  const Wordmark({super.key, required this.width});

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/images/frogless_wordmark.png',
    width: width,
    semanticLabel: 'frogless',
  );
}
