import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'data/app_settings.dart';
import 'screens/app_shell.dart';
import 'screens/intro_screen.dart';
import 'screens/login_screen.dart';
import 'theme.dart';

// TODO: move these to a config file (e.g. loaded via --dart-define or an
// untracked secrets.dart) before pushing this to a public GitHub repo.
const supabaseUrl = 'https://hxaeqptzryujfgbxbksf.supabase.co';
const supabaseAnonKey =
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Imh4YWVxcHR6cnl1amZnYnhia3NmIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODgzMzgxMjUsImV4cCI6MjEwMzkxNDEyNX0.u8xgGw90Gg56RZq7PAU3mChAS1rwuBDviz_v9RcqSiA';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);
  await AppSettings.load();
  final prefs = await SharedPreferences.getInstance();
  // The intro shows once. On the web, add ?intro to the address to see it
  // again (handy while working on it), e.g. http://localhost:8093/?intro
  final replayIntro = Uri.base.queryParameters.containsKey('intro');
  final seenIntro = !replayIntro && (prefs.getBool(introSeenKey) ?? false);
  runApp(FroglessApp(seenIntro: seenIntro));
}

class FroglessApp extends StatelessWidget {
  final bool seenIntro;
  const FroglessApp({super.key, required this.seenIntro});

  @override
  Widget build(BuildContext context) {
    final signedIn = Supabase.instance.client.auth.currentSession != null;
    return MaterialApp(
      title: 'frogless',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      scrollBehavior: const NoStretchScrollBehavior(),
      // Signed in → home. Otherwise, on first launch: the intro (ending
      // with "what brings you here"), then sign-in.
      // Signed out, sign-in always has the intro underneath it, so Back
      // goes there.
      onGenerateInitialRoutes: (_) => signedIn
          ? [MaterialPageRoute(builder: (_) => const AppShell())]
          : signedOutRoutes(showIntro: !seenIntro),
      onGenerateRoute: (_) => null,
    );
  }
}
