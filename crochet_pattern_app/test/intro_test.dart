// Widget tests for the first-launch intro: three cards, then the
// "What brings you to frogless?" question, on one swipeable strip.
// The illustrations loop forever, so these pump fixed durations instead of
// pumpAndSettle.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:crochet_pattern_app/screens/intro_screen.dart';
import 'package:crochet_pattern_app/screens/purpose_screen.dart';
import 'package:crochet_pattern_app/theme.dart';

import 'support/find_text.dart';

Future<List<String>> openIntro(
  WidgetTester tester, {
  Map<String, Object> saved = const {},
  bool startAtQuestion = false,
}) async {
  SharedPreferences.setMockInitialValues(saved);
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final finished = <String>[];
  await tester.pumpWidget(
    MaterialApp(
      theme: buildTheme(),
      home: IntroScreen(
        startAtQuestion: startAtQuestion,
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

FilledButton nextButton(WidgetTester tester) =>
    tester.widget<FilledButton>(find.byType(FilledButton));

/// A finger swipe across part of the screen (one page).
Future<void> swipe(WidgetTester tester, double dx) async {
  await tester.drag(find.byType(PageView), Offset(dx, 0));
  await settle(tester);
}

void main() {
  testWidgets('Next walks through the cards to the question, then Continue '
      'saves the answers and finishes', (tester) async {
    final finished = await openIntro(tester);
    expect(findText('Write it round by round'), findsOneWidget);

    for (final title in ['Every count, checked', 'Yarn and size, up front']) {
      await tester.tap(findText('Next'));
      await settle(tester);
      expect(findText(title), findsOneWidget);
    }

    await tester.tap(findText('Next'));
    await settle(tester);
    expect(findText('What brings you to frogless?'), findsOneWidget);
    // Continue waits for an answer.
    expect(findText('Continue'), findsOneWidget);
    expect(nextButton(tester).onPressed, isNull);
    expect(findText('Years'), findsNothing);

    await tester.tap(findText('Writing my own patterns'));
    await settle(tester);
    await tester.tap(findText('Years'));
    await settle(tester);
    await tester.tap(findText('Continue'));
    await tester.pump(const Duration(milliseconds: 100));

    expect(finished, ['done']);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(introSeenKey), isTrue);
    final answers = await loadOnboardingAnswers();
    expect(answers.purpose, Purpose.write);
    expect(answers.skill, Skill.confident);
  });

  testWidgets('you can swipe forward and back between cards and the question', (
    tester,
  ) async {
    await openIntro(tester);
    await swipe(tester, -250);
    expect(findText('Every count, checked'), findsOneWidget);
    await swipe(tester, 250);
    expect(findText('Write it round by round'), findsOneWidget);

    for (var i = 0; i < 3; i++) {
      await swipe(tester, -250);
    }
    expect(findText('What brings you to frogless?'), findsOneWidget);
    await tester.tap(findText('Planning yarn and size'));
    await settle(tester);

    // Back to a card and forward again: the answer is still there.
    await swipe(tester, 250);
    expect(findText('Yarn and size, up front'), findsOneWidget);
    await swipe(tester, -250);
    expect(nextButton(tester).onPressed, isNotNull);
  });

  testWidgets('Skip on a card jumps to the question; Skip there finishes '
      'without saving', (tester) async {
    final finished = await openIntro(tester);
    await tester.tap(findText('Skip'));
    await settle(tester);
    expect(findText('What brings you to frogless?'), findsOneWidget);
    expect(finished, isEmpty);

    await tester.tap(findText('Checking a pattern'));
    await settle(tester);
    await tester.tap(findText('Skip'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(finished, ['done']);
    final answers = await loadOnboardingAnswers();
    expect(answers.purpose, isNull);
  });

  testWidgets('a skill answer can be tapped off again', (tester) async {
    await openIntro(tester, startAtQuestion: true);
    await tester.tap(findText('Planning yarn and size'));
    await settle(tester);
    await tester.tap(findText('A year or two'));
    await tester.pump();
    await tester.tap(findText('A year or two'));
    await settle(tester);
    await tester.tap(findText('Continue'));
    await tester.pump(const Duration(milliseconds: 100));
    final answers = await loadOnboardingAnswers();
    expect(answers.purpose, Purpose.plan);
    expect(answers.skill, isNull);
  });

  testWidgets('opening on the question brings back earlier answers', (
    tester,
  ) async {
    await openIntro(
      tester,
      startAtQuestion: true,
      saved: {purposeKey: 'check', skillKey: 'some'},
    );
    await settle(tester);
    expect(findText('What brings you to frogless?'), findsOneWidget);
    expect(nextButton(tester).onPressed, isNotNull);
    expect(findText('A year or two'), findsOneWidget);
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
