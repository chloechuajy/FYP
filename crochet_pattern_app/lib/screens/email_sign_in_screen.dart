// Sign in with email: type your email, get a code (8 digits), type the code.
// No password and no separate sign-up: the first code creates the account.
// Codes are used instead of links so it works on phones without deep links.
//
// Supabase setup: Authentication → Emails → "Magic Link" template must
// include {{ .Token }} so the email shows the code.
//
// The sign-in screen underneath listens for the new session and goes home.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme.dart';
import '../widgets/brand/motion.dart';
import '../widgets/brand/paper_background.dart';

/// Must match Supabase → Authentication → Sign In / Providers → Email → "Email OTP Length".
const codeLength = 8;
const resendWait = Duration(seconds: 60);

class EmailSignInScreen extends StatefulWidget {
  /// Sends the code. Defaults to Supabase; tests pass their own.
  final Future<void> Function(String email)? sendCode;

  /// Checks the code. Defaults to Supabase; tests pass their own.
  final Future<void> Function(String email, String code)? verifyCode;

  const EmailSignInScreen({super.key, this.sendCode, this.verifyCode});

  @override
  State<EmailSignInScreen> createState() => _EmailSignInScreenState();
}

class _EmailSignInScreenState extends State<EmailSignInScreen> {
  final _emailField = TextEditingController();
  final _codeField = TextEditingController();
  final _codeFocus = FocusNode();

  String? _sentTo; // null until a code has been sent
  bool _busy = false;
  String? _error;
  int _resendIn = 0;
  Timer? _resendTimer;

  @override
  void dispose() {
    _emailField.dispose();
    _codeField.dispose();
    _codeFocus.dispose();
    _resendTimer?.cancel();
    super.dispose();
  }

  Future<void> _send(String email) =>
      (widget.sendCode ??
      (e) => Supabase.instance.client.auth.signInWithOtp(
        email: e,
        shouldCreateUser: true,
      ))(email);

  Future<void> _verify(String email, String code) =>
      (widget.verifyCode ??
      (e, c) => Supabase.instance.client.auth.verifyOTP(
        type: OtpType.email,
        email: e,
        token: c,
      ))(email, code);

  static bool looksLikeEmail(String s) =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s);

  Future<void> _sendCode() async {
    final email = _emailField.text.trim();
    if (!looksLikeEmail(email)) {
      setState(() => _error = 'That doesn\'t look like an email address.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _send(email);
      if (!mounted) return;
      setState(() {
        _sentTo = email;
        _codeField.clear();
      });
      _startResendTimer();
      _codeFocus.requestFocus();
    } catch (e) {
      if (mounted) setState(() => _error = _friendly(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _checkCode() async {
    final code = _codeField.text;
    if (code.length != codeLength || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _verify(_sentTo!, code);
      // Signed in: the sign-in screen below hears it and takes over.
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _friendly(e);
        _codeField.clear();
        _busy = false;
      });
      _codeFocus.requestFocus();
    }
  }

  void _startResendTimer() {
    _resendTimer?.cancel();
    setState(() => _resendIn = resendWait.inSeconds);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _resendIn--);
      if (_resendIn <= 0) t.cancel();
    });
  }

  void _changeEmail() {
    _resendTimer?.cancel();
    setState(() {
      _sentTo = null;
      _error = null;
      _resendIn = 0;
    });
  }

  String _friendly(Object e) {
    final msg = (e is AuthException ? e.message : '$e').toLowerCase();
    if (msg.contains('expired') ||
        msg.contains('invalid') ||
        msg.contains('token')) {
      return 'That code didn\'t work. Check it, or send a new one.';
    }
    if (msg.contains('rate') ||
        msg.contains('seconds') ||
        msg.contains('too many')) {
      return 'Too many emails just now. Wait a minute and try again.';
    }
    if (msg.contains('signups not allowed') || msg.contains('not enabled')) {
      return 'Email sign-in isn\'t switched on yet. Continue as a guest for now.';
    }
    return 'Something went wrong. Check your connection and try again.';
  }

  @override
  Widget build(BuildContext context) {
    final codeStep = _sentTo != null;
    return Scaffold(
      body: PaperBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 24, 24),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: IconButton(
                      tooltip: codeStep ? 'Change email' : 'Back',
                      onPressed: codeStep
                          ? _changeEmail
                          : () => Navigator.of(context).maybePop(),
                      icon: const Icon(
                        Icons.arrow_back_rounded,
                        color: Pond.darkGreen,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 320),
                      switchInCurve: Curves.easeOutCubic,
                      transitionBuilder: (child, a) => FadeTransition(
                        opacity: a,
                        child: SlideTransition(
                          position: Tween(
                            begin: const Offset(0.05, 0),
                            end: Offset.zero,
                          ).animate(a),
                          child: child,
                        ),
                      ),
                      child: codeStep ? _codeStep() : _emailStep(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _emailStep() {
    return Column(
      key: const ValueKey('email'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        const _Title('What\'s your email?'),
        const SizedBox(height: 8),
        const _Body(
          'We\'ll send you a $codeLength-digit code. No password needed, and new emails get an account straight away.',
        ),
        const SizedBox(height: 28),
        TextField(
          controller: _emailField,
          autofocus: true,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          autocorrect: false,
          textInputAction: TextInputAction.send,
          onSubmitted: (_) => _sendCode(),
          onChanged: (_) =>
              _error == null ? null : setState(() => _error = null),
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: Pond.darkGreen,
          ),
          decoration: _fieldDecoration(
            hint: 'you@example.com',
            icon: Icons.mail_outline_rounded,
          ),
        ),
        _ErrorLine(_error),
        const SizedBox(height: 20),
        _PrimaryButton(
          label: 'Send code',
          busy: _busy,
          onPressed: _busy ? null : _sendCode,
        ),
      ],
    );
  }

  Widget _codeStep() {
    return Column(
      key: const ValueKey('code'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        const _Title('Check your email'),
        const SizedBox(height: 8),
        Text.rich(
          TextSpan(
            children: [
              const TextSpan(text: 'We sent a $codeLength-digit code to '),
              TextSpan(
                text: _sentTo,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: Pond.darkGreen,
                ),
              ),
              TextSpan(text: noOrphan('. It can take a minute to arrive.')),
            ],
          ),
          style: _Body.style,
        ),
        const SizedBox(height: 28),
        CodeBoxes(
          controller: _codeField,
          focusNode: _codeFocus,
          enabled: !_busy,
          hasError: _error != null,
          onChanged: (code) {
            if (_error != null) setState(() => _error = null);
            if (code.length == codeLength) _checkCode();
          },
        ),
        _ErrorLine(_error),
        const SizedBox(height: 20),
        _PrimaryButton(
          label: 'Sign in',
          busy: _busy,
          onPressed: _busy || _codeField.text.length != codeLength
              ? null
              : _checkCode,
        ),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            TextButton(
              onPressed: _resendIn > 0 || _busy ? null : _sendCode,
              style: TextButton.styleFrom(foregroundColor: Pond.teal),
              child: Text(
                _resendIn > 0
                    ? 'Send a new code in ${_resendIn}s'
                    : 'Send a new code',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            Text(
              '·',
              style: TextStyle(color: Pond.darkGreen.withValues(alpha: 0.4)),
            ),
            TextButton(
              onPressed: _busy ? null : _changeEmail,
              style: TextButton.styleFrom(foregroundColor: Pond.teal),
              child: const Text(
                'Change email',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

InputDecoration _fieldDecoration({
  required String hint,
  required IconData icon,
}) {
  OutlineInputBorder border(Color c, double w) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(18),
    borderSide: BorderSide(color: c, width: w),
  );
  return InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(
      color: Pond.darkGreen.withValues(alpha: 0.35),
      fontWeight: FontWeight.w600,
    ),
    prefixIcon: Icon(icon, color: Pond.darkGreen.withValues(alpha: 0.6)),
    filled: true,
    fillColor: Colors.white,
    contentPadding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
    enabledBorder: border(const Color(0x4D0A3323), 1.5),
    focusedBorder: border(Pond.teal, 2),
  );
}

/// Six boxes over one hidden text field, so paste and SMS/email autofill work.
class CodeBoxes extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool enabled;
  final bool hasError;
  final ValueChanged<String> onChanged;

  const CodeBoxes({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.enabled,
    required this.hasError,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // The real field: invisible, but it takes the taps and the typing.
        Positioned.fill(
          child: Opacity(
            opacity: 0,
            child: TextField(
              key: const Key('code-field'),
              controller: controller,
              focusNode: focusNode,
              enabled: enabled,
              autofocus: true,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(codeLength),
              ],
              showCursor: false,
              onChanged: onChanged,
            ),
          ),
        ),
        IgnorePointer(
          child: AnimatedBuilder(
            animation: Listenable.merge([controller, focusNode]),
            builder: (context, _) {
              final code = controller.text;
              return Row(
                children: [
                  for (var i = 0; i < codeLength; i++) ...[
                    if (i > 0) SizedBox(width: i == codeLength ~/ 2 ? 12 : 6),
                    Expanded(
                      child: _box(
                        i < code.length ? code[i] : '',
                        focusNode.hasFocus && i == code.length,
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _box(String digit, bool current) {
    final borderColor = hasError
        ? Pond.rose
        : current
        ? Pond.teal
        : digit.isNotEmpty
        ? Pond.darkGreen.withValues(alpha: 0.5)
        : const Color(0x4D0A3323);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      height: 54,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: digit.isNotEmpty ? Pond.beige : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: borderColor,
          width: current || hasError ? 2 : 1.5,
        ),
      ),
      child: AnimatedScale(
        scale: digit.isEmpty ? 0.6 : 1,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutBack,
        child: Text(
          digit,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: Pond.darkGreen,
          ),
        ),
      ),
    );
  }
}

class _Title extends StatelessWidget {
  final String text;
  const _Title(this.text);

  @override
  Widget build(BuildContext context) =>
      Text(noOrphan(text), style: headingStyle);
}

class _Body extends StatelessWidget {
  final String text;
  const _Body(this.text);

  static final style = TextStyle(
    fontSize: 16,
    height: 1.45,
    fontWeight: FontWeight.w600,
    color: Pond.darkGreen.withValues(alpha: 0.72),
  );

  @override
  Widget build(BuildContext context) => Text(noOrphan(text), style: style);
}

class _ErrorLine extends StatelessWidget {
  final String? message;
  const _ErrorLine(this.message);

  @override
  Widget build(BuildContext context) => AnimatedSize(
    duration: const Duration(milliseconds: 200),
    child: message == null
        ? const SizedBox(width: double.infinity)
        : Padding(
            padding: const EdgeInsets.only(top: 10, left: 4),
            child: Row(
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  size: 18,
                  color: Color(0xFFB0605A),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    message!,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFB0605A),
                    ),
                  ),
                ),
              ],
            ),
          ),
  );
}

class _PrimaryButton extends StatelessWidget {
  final String label;
  final bool busy;
  final VoidCallback? onPressed;
  const _PrimaryButton({
    required this.label,
    required this.busy,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) => Squish(
    child: FilledButton(
      // While busy the button keeps its colour (so the spinner shows) but does nothing.
      onPressed: busy ? () {} : onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: Pond.darkGreen,
        foregroundColor: Pond.beige,
        disabledBackgroundColor: Pond.darkGreen.withValues(alpha: 0.12),
        disabledForegroundColor: Pond.darkGreen.withValues(alpha: 0.4),
        minimumSize: const Size.fromHeight(56),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        textStyle: const TextStyle(
          fontFamily: bodyFont,
          fontSize: 16,
          fontWeight: FontWeight.w800,
        ),
      ),
      child: busy
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: Pond.beige,
              ),
            )
          : Text(label),
    ),
  );
}
