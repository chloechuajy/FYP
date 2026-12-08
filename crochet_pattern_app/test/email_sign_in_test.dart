// Widget tests for email sign-in (email → 6-digit code). Supabase is swapped
// for fakes so no network is used.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;
import 'package:crochet_pattern_app/screens/email_sign_in_screen.dart';
import 'package:crochet_pattern_app/theme.dart';

import 'support/find_text.dart';

class FakeAuth {
  final sent = <String>[];
  final tried = <String>[];
  String goodCode = '12345678';

  Future<void> send(String email) async => sent.add(email);
  Future<void> verify(String email, String code) async {
    tried.add('$email:$code');
    if (code != goodCode) {
      throw const AuthException('Token has expired or is invalid');
    }
  }
}

Future<FakeAuth> openEmail(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final auth = FakeAuth();
  await tester.pumpWidget(
    MaterialApp(
      theme: buildTheme(),
      home: EmailSignInScreen(sendCode: auth.send, verifyCode: auth.verify),
    ),
  );
  await tester.pump();
  return auth;
}

Future<void> sendTo(WidgetTester tester, String email) async {
  await tester.enterText(find.byType(TextField), email);
  await tester.tap(findText('Send code'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  testWidgets('a bad email is caught before anything is sent', (tester) async {
    final auth = await openEmail(tester);
    await sendTo(tester, 'not-an-email');
    expect(auth.sent, isEmpty);
    expect(
      findText('That doesn\'t look like an email address.'),
      findsOneWidget,
    );
  });

  testWidgets('sends a code, then signs in when all six digits are typed', (
    tester,
  ) async {
    final auth = await openEmail(tester);
    await sendTo(tester, ' maker@example.com ');
    expect(auth.sent, ['maker@example.com']);
    expect(findText('Check your email'), findsOneWidget);
    expect(findText('Send a new code in 60s'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('code-field')), '12345678');
    await tester.pump();
    expect(auth.tried, ['maker@example.com:12345678']);
    expect(find.textContaining('didn\'t work'), findsNothing);
    // Let the resend countdown run out so no timer is left pending.
    await tester.pump(const Duration(seconds: 61));
  });

  testWidgets('a wrong code shows a friendly error and clears the boxes', (
    tester,
  ) async {
    final auth = await openEmail(tester);
    await sendTo(tester, 'maker@example.com');
    await tester.enterText(find.byKey(const Key('code-field')), '99999999');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(auth.tried, ['maker@example.com:99999999']);
    expect(
      findText('That code didn\'t work. Check it, or send a new one.'),
      findsOneWidget,
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('code-field')))
          .controller!
          .text,
      isEmpty,
    );
    await tester.pump(const Duration(seconds: 61));
  });

  testWidgets(
    'resend unlocks after the countdown, and Change email goes back',
    (tester) async {
      final auth = await openEmail(tester);
      await sendTo(tester, 'maker@example.com');
      await tester.pump(const Duration(seconds: 61));
      await tester.tap(findText('Send a new code'));
      await tester.pump();
      expect(auth.sent, ['maker@example.com', 'maker@example.com']);

      await tester.tap(findText('Change email'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(findText('What\'s your email?'), findsOneWidget);
    },
  );

  testWidgets('all eight code boxes fit on a small phone', (tester) async {
    tester.view.physicalSize = const Size(320 * 3, 640 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final auth = FakeAuth();
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: EmailSignInScreen(
          sendCode: auth.send,
          verifyCode: (_, _) async {},
        ),
      ),
    );
    await tester.pump();
    await sendTo(tester, 'maker@example.com');
    await tester.enterText(find.byKey(const Key('code-field')), '1234567');
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    for (final d in '1234567'.split('')) {
      expect(findText(d), findsOneWidget);
    }
    await tester.pump(const Duration(seconds: 61));
  });
}
