import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'theme.dart';

// TODO: move these to a config file (e.g. loaded via --dart-define or an
// untracked secrets.dart) before pushing this to a public GitHub repo.
const supabaseUrl = 'https://hxaeqptzryujfgbxbksf.supabase.co';
const supabaseAnonKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Imh4YWVxcHR6cnl1amZnYnhia3NmIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODgzMzgxMjUsImV4cCI6MjEwMzkxNDEyNX0.u8xgGw90Gg56RZq7PAU3mChAS1rwuBDviz_v9RcqSiA';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);
  runApp(const StitchLogicApp());
}

class StitchLogicApp extends StatelessWidget {
  const StitchLogicApp({super.key});

  @override
  Widget build(BuildContext context) {
    final signedIn = Supabase.instance.client.auth.currentSession != null;
    return MaterialApp(
      title: 'StitchLogic',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      scrollBehavior: const NoStretchScrollBehavior(),
      home: signedIn ? const HomeScreen() : const LoginScreen(),
    );
  }
}
