// Throwaway: opens the builder on the sample pattern with no backend.
import 'package:flutter/material.dart';
import 'package:crochet_pattern_app/data/dummy_data.dart';
import 'package:crochet_pattern_app/screens/step_builder_screen.dart';
import 'package:crochet_pattern_app/theme.dart';

void main() => runApp(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: StepBuilderScreen(initialPattern: buildDummyPattern()),
    ));
