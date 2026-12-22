// The signed-in app: two tabs, Patterns and You, in a floating bar with
// "New" between them (start from scratch, or import a pattern). Each tab
// keeps its place while you look at the other.

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/dummy_data.dart';
import '../data/pattern_repository.dart';
import '../data/project_store.dart';
import '../models/pattern_models.dart';
import '../widgets/brand/bubble_nav_bar.dart';
import '../widgets/brand/paper_background.dart';
import 'counter_screen.dart';
import 'home_screen.dart';
import 'import_screen.dart';
import 'intro_screen.dart';
import 'login_screen.dart';
import 'new_screen.dart';
import 'project_screen.dart';
import 'step_builder_screen.dart';
import 'you_screen.dart';

class AppShell extends StatefulWidget {
  /// Loads the saved patterns. Defaults to Supabase; tests pass their own.
  final Future<List<PatternSummary>> Function()? loadPatterns;

  /// Who is signed in. Defaults to Supabase; tests pass their own.
  final User? Function()? currentUser;

  /// For the Import tab. Default to the server; tests pass their own.
  final PatternReader? importReader;
  final Future<List<StitchType>> Function()? loadStitchTypes;
  final PatternSaver? savePattern;

  const AppShell({
    super.key,
    this.loadPatterns,
    this.currentUser,
    this.importReader,
    this.loadStitchTypes,
    this.savePattern,
  });

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _tab = 0;

  /// Bumped when a pattern is added, so Patterns reloads.
  final _changes = ValueNotifier(0);

  User? get _user => widget.currentUser != null
      ? widget.currentUser!()
      : Supabase.instance.client.auth.currentUser;

  Future<void> _replayIntro() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            IntroScreen(onFinished: (ctx) => Navigator.of(ctx).pop()),
      ),
    );
  }

  Future<void> _signOut() async {
    await Supabase.instance.client.auth.signOut();
    if (!mounted) return;
    // Sign-in, with the intro underneath it for Back.
    final nav = Navigator.of(context);
    final routes = signedOutRoutes(showIntro: false);
    nav.pushAndRemoveUntil(routes.first, (_) => false);
    for (final r in routes.skip(1)) {
      nav.push(r);
    }
  }

  @override
  void dispose() {
    _changes.dispose();
    super.dispose();
  }

  /// Opens the New screen from the Pattern Library (+) button.
  Future<void> _openNewScreen() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (routeCtx) => NewScreen(
          showBack: true,
          onChoose: (choice) => _handleNewChoice(routeCtx, choice),
          onSelectShape: (shape) => _handleStarterShape(routeCtx, shape),
        ),
      ),
    );
  }

  /// Runs the chosen action from the New screen. Only reloads patterns and
  /// closes the New screen when the user actually creates or saves something —
  /// pressing Cancel keeps you on New.
  Future<void> _handleNewChoice(BuildContext hostCtx, NewChoice choice) async {
    var completed = false;
    switch (choice) {
      case NewChoice.scratch:
        completed = await startNewPattern(hostCtx);
      case NewChoice.import:
        completed = await showImportPatternDialog(
          hostCtx,
          reader: widget.importReader,
          loadTypes: widget.loadStitchTypes,
          saver: widget.savePattern,
        );
      case NewChoice.project:
        final project = await createNewProject(hostCtx);
        if (project != null && hostCtx.mounted) {
          completed = true;
          final store = ProjectStore();
          final state = await store.load();
          List<PatternSummary> patterns = const [];
          try {
            final load = widget.loadPatterns ?? PatternRepository().listPatterns;
            patterns = await load();
          } catch (_) {}
          if (!hostCtx.mounted) return;
          await Navigator.of(hostCtx).push<void>(
            MaterialPageRoute(
              builder: (_) => ProjectScreen(
                project: project,
                allPatterns: patterns,
                projectState: state,
                loadPatterns: widget.loadPatterns,
              ),
            ),
          );
        }
      case NewChoice.sample:
        completed = true;
        await Navigator.of(hostCtx).push<void>(
          MaterialPageRoute(
            builder: (_) =>
                StepBuilderScreen(initialPattern: buildDummyPattern()),
          ),
        );
    }
    if (!completed) return;
    _changes.value++; // Patterns & Counter reload
    if (hostCtx.mounted && Navigator.of(hostCtx).canPop()) {
      Navigator.of(hostCtx).pop();
    }
  }

  /// Opens a ready-to-edit base amigurumi shape from the New screen.
  Future<void> _handleStarterShape(
    BuildContext hostCtx,
    StarterShape shape,
  ) async {
    await Navigator.of(hostCtx).push<void>(
      MaterialPageRoute(
        builder: (_) => StepBuilderScreen(
          initialPattern: buildStarterShapePattern(shape),
        ),
      ),
    );
    _changes.value++;
    if (hostCtx.mounted && Navigator.of(hostCtx).canPop()) {
      Navigator.of(hostCtx).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // The bar floats over the paper, so let the page run underneath it.
      extendBody: true,
      body: PaperBackground(
        child: IndexedStack(
          index: _tab,
          children: [
            HomeScreen(
              loadPatterns: widget.loadPatterns,
              changes: _changes,
              onReplayIntro: _replayIntro,
              onOpenNew: _openNewScreen,
            ),
            CounterScreen(
              loadPatterns: widget.loadPatterns,
              changes: _changes,
            ),
            YouScreen(
              user: _user,
              onReplayIntro: _replayIntro,
              onSignOut: _signOut,
              loadPatterns: widget.loadPatterns,
              changes: _changes,
            ),
          ],
        ),
      ),
      bottomNavigationBar: BubbleNavBar(
        selected: _tab,
        onSelect: (i) => setState(() => _tab = i),
        items: const [
          BubbleNavItem(
            icon: Icons.grid_view_outlined,
            selectedIcon: Icons.grid_view_rounded,
            label: 'Patterns',
          ),
          BubbleNavItem(
            icon: Icons.timelapse_outlined,
            selectedIcon: Icons.timelapse_rounded,
            label: 'Counter',
          ),
          BubbleNavItem(
            icon: Icons.person_outline_rounded,
            selectedIcon: Icons.person_rounded,
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
