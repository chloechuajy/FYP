// Shared top header for main tab screens (Pattern Library, New, You):
// Frogless logo + title in the exact same size, weight, and spacing everywhere.

import 'package:flutter/material.dart';

import '../../theme.dart';

class TabPageHeader extends StatelessWidget {
  final String title;
  final List<Widget> trailing;

  const TabPageHeader({
    super.key,
    required this.title,
    this.trailing = const [],
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
      child: SizedBox(
        height: 46,
        child: Row(
          children: [
            Image.asset(
              'assets/images/frogless_logo.png',
              width: 34,
              excludeFromSemantics: true,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: bodyFont,
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                  color: Pond.darkGreen,
                ),
              ),
            ),
            ...trailing,
          ],
        ),
      ),
    );
  }
}
