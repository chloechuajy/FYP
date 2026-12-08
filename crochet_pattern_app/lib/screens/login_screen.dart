// Sign-in: Google, email code, or guest. There is no separate sign-up: the
// first sign-in creates the account. Guests use Supabase anonymous sign-in.
//
// Google must be switched on in the Supabase dashboard
// (Authentication → Providers), and this app's address added under
// Authentication → URL Configuration → Redirect URLs.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../main.dart' show supabaseAnonKey, supabaseUrl;
import '../theme.dart';
import '../widgets/brand/motion.dart';
import '../widgets/brand/paper_background.dart';
import '../widgets/brand/wordmark.dart';
import 'email_sign_in_screen.dart';
import 'home_screen.dart';
import 'intro_screen.dart';

/// Where Google sends the user back to on Android and iOS. Needs a
/// matching deep link set up in the Android and iOS projects.
const mobileAuthRedirect = 'io.frogless.app://login-callback';

/// The screens for someone signed out. With [showIntro] they start on the
/// first intro card; otherwise on sign-in, with the intro's question page
/// underneath so Back still goes somewhere.
List<Route<void>> signedOutRoutes({required bool showIntro}) => [
  MaterialPageRoute(
    builder: (_) => IntroScreen(
      startAtQuestion: !showIntro,
      onFinished: (ctx) => Navigator.of(ctx).push(LoginScreen.route()),
    ),
  ),
  if (!showIntro) MaterialPageRoute(builder: (_) => const LoginScreen()),
];

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  /// A soft fade-and-rise into sign-in, used after the intro.
  static Route<void> route() => PageRouteBuilder(
    transitionDuration: const Duration(milliseconds: 550),
    pageBuilder: (_, _, _) => const LoginScreen(),
    transitionsBuilder: (_, a, _, child) {
      final c = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: c,
        child: ScaleTransition(
          scale: Tween(begin: 1.04, end: 1.0).animate(c),
          child: child,
        ),
      );
    },
  );

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

enum _Way { google, guest }

/// Which sign-in options are switched on in Supabase, e.g. {google: false}.
/// Read from the project's public auth settings; null if it couldn't be read.
Future<Map<String, bool>?> _fetchEnabledProviders() async {
  try {
    final res = await http
        .get(
          Uri.parse('$supabaseUrl/auth/v1/settings'),
          headers: {'apikey': supabaseAnonKey},
        )
        .timeout(const Duration(seconds: 6));
    if (res.statusCode != 200) return null;
    final external = (jsonDecode(res.body) as Map)['external'] as Map;
    return {for (final e in external.entries) '${e.key}': e.value == true};
  } catch (_) {
    return null;
  }
}

class _LoginScreenState extends State<LoginScreen> {
  _Way? _busy;
  bool _leaving = false;
  StreamSubscription<AuthState>? _authSub;
  Map<String, bool>? _enabled;

  @override
  void initState() {
    super.initState();
    _fetchEnabledProviders().then((m) {
      if (mounted) _enabled = m;
    });
    // Google finishes in the browser and come back here signed in.
    _authSub = Supabase.instance.client.auth.onAuthStateChange.listen((s) {
      if (s.session != null) _goHome();
    });
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  void _goHome() {
    if (_leaving || !mounted) return;
    _leaving = true;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const HomeScreen()),
      (_) => false,
    );
  }

  Future<void> _run(
    _Way way,
    Future<void> Function(GoTrueClient auth) action,
  ) async {
    setState(() => _busy = way);
    try {
      await action(Supabase.instance.client.auth);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(_friendly(e))));
    } finally {
      if (mounted && !_leaving) setState(() => _busy = null);
    }
  }

  String _friendly(Object e) {
    final msg = e is AuthException ? e.message : '$e';
    if (msg.toLowerCase().contains('provider is not enabled')) {
      return 'That sign-in option isn\'t switched on yet. Continue as a guest for now.';
    }
    return 'Could not sign in: $msg';
  }

  Future<void> _oauth(_Way way, OAuthProvider provider) async {
    // If the option is switched off in Supabase, say so here instead of
    // sending the person to a raw error page.
    if (_enabled?[provider.name] == false) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Google sign-in isn\'t set up yet. Use email, or continue as a guest.',
            ),
          ),
        );
      return;
    }
    return _run(way, (auth) async {
      await auth.signInWithOAuth(
        provider,
        redirectTo: kIsWeb ? Uri.base.origin : mobileAuthRedirect,
        authScreenLaunchMode: kIsWeb
            ? LaunchMode.platformDefault
            : LaunchMode.externalApplication,
      );
    });
  }

  void _email() =>
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const EmailSignInScreen()));

  Future<void> _guest() => _run(_Way.guest, (auth) async {
    if (auth.currentSession == null) await auth.signInAnonymously();
    _goHome();
  });

  @override
  Widget build(BuildContext context) {
    final busy = _busy != null;
    final canGoBack = Navigator.of(context).canPop();
    return Scaffold(
      body: PaperBackground(
        child: SafeArea(
          child: Stack(
            children: [
              Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(28, 24, 28, 16),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 400),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: PopAndFloat(
                            child: Image.asset(
                              'assets/images/frogless_logo.png',
                              width: 200,
                              semanticLabel: 'A frog holding a crochet hook and a ball of yarn',
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        FadeSlideIn(
                          delay: const Duration(milliseconds: 250),
                          child: const Center(child: Wordmark(width: 230)),
                        ),
                        const SizedBox(height: 18),
                        FadeSlideIn(
                          delay: const Duration(milliseconds: 400),
                          child: Text(
                            'Rip it less. Stitch it right.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: Pond.darkGreen.withValues(alpha: 0.75),
                            ),
                          ),
                        ),
                        const SizedBox(height: 44),
                        FadeSlideIn(
                          delay: const Duration(milliseconds: 550),
                          child: _SignInButton(
                            label: 'Continue with Google',
                            icon: SvgPicture.string(
                              _googleG,
                              width: 20,
                              height: 20,
                            ),
                            background: Colors.white,
                            foreground: Pond.darkGreen,
                            busy: _busy == _Way.google,
                            onPressed: busy
                                ? null
                                : () =>
                                      _oauth(_Way.google, OAuthProvider.google),
                          ),
                        ),
                        const SizedBox(height: 12),
                        FadeSlideIn(
                          delay: const Duration(milliseconds: 640),
                          child: _SignInButton(
                            label: 'Continue with email',
                            icon: const Icon(
                              Icons.mail_outline_rounded,
                              size: 22,
                            ),
                            background: Pond.beige,
                            foreground: Pond.teal,
                            busy: false,
                            onPressed: busy ? null : _email,
                          ),
                        ),
                        const SizedBox(height: 14),
                        FadeSlideIn(
                          delay: const Duration(milliseconds: 730),
                          child: Text(
                            noOrphan(
                              'New here? Signing in creates your account.',
                            ),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.5,
                              color: Pond.darkGreen.withValues(alpha: 0.55),
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        FadeSlideIn(
                          delay: const Duration(milliseconds: 810),
                          child: Center(
                            child: TextButton(
                              onPressed: busy ? null : _guest,
                              style: TextButton.styleFrom(
                                foregroundColor: Pond.teal,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 10,
                                ),
                              ),
                              child: _busy == _Way.guest
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Pond.teal,
                                      ),
                                    )
                                  : const Text.rich(
                                      TextSpan(
                                        text: 'Just looking? ',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                        children: [
                                          TextSpan(
                                            text: 'Continue as guest',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w800,
                                              decoration:
                                                  TextDecoration.underline,
                                            ),
                                          ),
                                        ],
                                      ),
                                      style: TextStyle(fontSize: 14.5),
                                    ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              // Back to the intro's last page ("What brings you to frogless?").
              if (canGoBack)
                Positioned(
                  top: 4,
                  left: 4,
                  child: IconButton(
                    tooltip: 'Back',
                    color: Pond.darkGreen,
                    icon: const Icon(Icons.arrow_back_rounded),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One outline colour for every sign-in button.
const _buttonOutline = Color(0x4D0A3323); // Pond.darkGreen at 30%

class _SignInButton extends StatelessWidget {
  final String label;
  final Widget icon;
  final Color background;
  final Color foreground;
  final bool busy;
  final VoidCallback? onPressed;

  const _SignInButton({
    required this.label,
    required this.icon,
    required this.background,
    required this.foreground,
    required this.busy,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Squish(
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: background,
          foregroundColor: foreground,
          disabledBackgroundColor: background.withValues(alpha: 0.6),
          disabledForegroundColor: foreground.withValues(alpha: 0.6),
          minimumSize: const Size.fromHeight(56),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
            side: const BorderSide(color: _buttonOutline, width: 1.5),
          ),
          textStyle: const TextStyle(
            fontFamily: bodyFont,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 24,
              height: 24,
              child: Center(
                child: busy
                    ? SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: foreground,
                        ),
                      )
                    : icon,
              ),
            ),
            const SizedBox(width: 12),
            Text(label),
          ],
        ),
      ),
    );
  }
}

/// Google's standard four-colour "G".
const _googleG = '''
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48">
<path fill="#EA4335" d="M24 9.5c3.54 0 6.71 1.22 9.21 3.6l6.85-6.85C35.9 2.38 30.47 0 24 0 14.62 0 6.51 5.38 2.56 13.22l7.98 6.19C12.43 12.72 17.74 9.5 24 9.5z"/>
<path fill="#4285F4" d="M46.98 24.55c0-1.57-.15-3.09-.38-4.55H24v9.02h12.94c-.58 2.96-2.26 5.48-4.78 7.18l7.73 6c4.51-4.18 7.09-10.36 7.09-17.65z"/>
<path fill="#FBBC05" d="M10.53 28.59c-.48-1.45-.76-2.99-.76-4.59s.27-3.14.76-4.59l-7.98-6.19C.92 16.46 0 20.12 0 24c0 3.88.92 7.54 2.56 10.78l7.97-6.19z"/>
<path fill="#34A853" d="M24 48c6.48 0 11.93-2.13 15.89-5.81l-7.73-6c-2.15 1.45-4.92 2.3-8.16 2.3-6.26 0-11.57-3.22-13.47-8.91l-7.98 6.19C6.51 42.62 14.62 48 24 48z"/>
</svg>
''';
