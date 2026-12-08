import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Like find.text, but treats the non-breaking spaces from noOrphan() as
/// ordinary spaces, so tests can use the wording as written.
Finder findText(String text) => find.byWidgetPredicate(
  // Every Text builds a RichText underneath; matching only those finds each
  // piece of text once.
  (w) =>
      w is RichText &&
      w.text.toPlainText().replaceAll(' ', ' ') == text,
  description: 'text "$text"',
);
