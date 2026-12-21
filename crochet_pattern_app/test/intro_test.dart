// Widget tests for the first-launch intro: three cards on one swipeable
// strip.
// The illustrations loop forever, so these pump fixed durations instead of
// pumpAndSettle.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:crochet_pattern_app/screens/intro_screen.dart';
import 'package:crochet_pattern_app/theme.dart';

import 'support/find_text.dart';

Future<List<String>> openIntro(
  WidgetTester tester, {
  bool startAtEnd = false,
}) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final finished = <String>[];
  await tester.pumpWidget(
    MaterialApp(
      theme: buildTheme(),
      home: IntroScreen(
        startAtEnd: startAtEnd,
        onFinished: (_) => finished.add('done'),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 500));
  return finished;
}

/// Lets page turns, scrolling and fades finish. (pumpAndSettle would wait
/// forever on the looping illustrations.)
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 15; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// A finger swipe across part of the screen (one page).
Future<void> swipe(WidgetTester tester, double dx) async {
  await tester.drag(find.byType(PageView), Offset(dx, 0));
  await settle(tester);
}

void main() {
  testWidgets('Next walks through the cards, then Get started finishes', (
    tester,
  ) async {
    final finished = await openIntro(tester);
    expect(findText('Write it round by round'), findsOneWidget);

    for (final title in ['Every count, checked', 'Yarn and size, up front']) {
      await tester.tap(findText('Next'));
      await settle(tester);
      expect(findText(title), findsOneWidget);
    }
    expect(findText('Get started'), findsOneWidget);
    expect(finished, isEmpty);

    await tester.tap(findText('Get started'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(finished, ['done']);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(introSeenKey), isTrue);
  });

  testWidgets('you can swipe forward and back between the cards', (
    tester,
  ) async {
    await openIntro(tester);
    await swipe(tester, -250);
    expect(findText('Every count, checked'), findsOneWidget);
    await swipe(tester, 250);
    expect(findText('Write it round by round'), findsOneWidget);
    await swipe(tester, -250);
    await swipe(tester, -250);
    expect(findText('Yarn and size, up front'), findsOneWidget);
  });

  testWidgets('Skip finishes straight away', (tester) async {
    final finished = await openIntro(tester);
    await tester.tap(findText('Skip'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(finished, ['done']);
  });

  testWidgets('it can open on the last card (under sign-in)', (tester) async {
    await openIntro(tester, startAtEnd: true);
    await settle(tester);
    expect(findText('Yarn and size, up front'), findsOneWidget);
    expect(findText('Get started'), findsOneWidget);
  });

  testWidgets(
    'with reduced motion the cards stand still and show their content',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(),
          home: MediaQuery(
            data: const MediaQueryData(
              disableAnimations: true,
              size: Size(390, 844),
            ),
            child: IntroScreen(onFinished: (_) {}),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(findText('(sc, inc) × 6'), findsOneWidget);
    },
  );
}
