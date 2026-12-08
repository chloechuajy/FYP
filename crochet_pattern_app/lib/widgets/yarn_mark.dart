// The yarn ball icon: the hand-drawn ball with its loose strand
// (assets/images/yarn.png).

import 'package:flutter/material.dart';

class YarnMark extends StatelessWidget {
  final double size;
  const YarnMark({super.key, this.size = 48});

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: Image.asset(
      'assets/images/yarn.png',
      fit: BoxFit.contain,
      excludeFromSemantics: true,
    ),
  );
}
