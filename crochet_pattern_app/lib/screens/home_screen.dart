// "Your patterns": start a new pattern, open the sample, or reopen a saved one.
// The wording follows what the person said they're here for in the intro.

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/dummy_data.dart';
import '../data/pattern_repository.dart';
import '../models/pattern_models.dart';
import '../theme.dart';
import '../widgets/brand/motion.dart';
import '../widgets/brand/paper_background.dart';
import '../widgets/brand/wordmark.dart';
import '../widgets/yarn_mark.dart';
import 'login_screen.dart';
import 'purpose_screen.dart';
import 'step_builder_screen.dart';

/// Faint dark-green outline used on cards, as on the intro.
const _cardEdge = Color(0x260A3323);

class HomeScreen extends StatefulWidget {
  /// Loads the saved patterns. Defaults to Supabase; tests pass their own.
  final Future<List<PatternSummary>> Function()? loadPatterns;

  /// Who is signed in. Defaults to Supabase; tests pass their own.
  final User? Function()? currentUser;

  const HomeScreen({super.key, this.loadPatterns, this.currentUser});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<PatternSummary>? _patterns;
  String? _error;
  Purpose? _purpose;

  User? get _user => widget.currentUser != null
      ? widget.currentUser!()
      : Supabase.instance.client.auth.currentUser;

  @override
  void initState() {
    super.initState();
    _refresh();
    loadOnboardingAnswers().then((a) {
      if (mounted) setState(() => _purpose = a.purpose);
    });
  }

  Future<void> _refresh() async {
    try {
      final load = widget.loadPatterns ?? PatternRepository().listPatterns;
      final list = await load();
      if (!mounted) return;
      setState(() {
        _patterns = list;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(
        () => _error = 'Couldn\'t load your patterns. Pull down to try again.',
      );
    }
  }

  Future<void> _open(StepBuilderScreen screen) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    if (mounted) _refresh();
  }

  Future<void> _newPattern() async {
    final pattern = await showDialog<CrochetPattern>(
      context: context,
      builder: (_) => const _NewPatternDialog(),
    );
    if (pattern != null && mounted) {
      _open(StepBuilderScreen(initialPattern: pattern));
    }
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

  /// The line under "Your patterns", and the new-pattern card's words,
  /// for what they said brings them here.
  ({String intro, String newTitle, String newDetail})
  get _words => switch (_purpose) {
    Purpose.check => (
      intro:
          'Type in a pattern round by round and frogless checks every count.',
      newTitle: 'Check a pattern',
      newDetail: 'Type it in and see which rounds don\'t add up.',
    ),
    Purpose.plan => (
      intro: 'See how much yarn a pattern needs and how big it will be.',
      newTitle: 'Start a new pattern',
      newDetail: 'Add its rounds to get yarn and size.',
    ),
    _ => (
      intro: 'Build it round by round, with every count kept right.',
      newTitle: 'Start a new pattern',
      newDetail: 'Name it, pick your yarn and hook, then add rounds.',
    ),
  };

  @override
  Widget build(BuildContext context) {
    final patterns = _patterns;
    final words = _words;
    return Scaffold(
      body: PaperBackground(
        child: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                children: [
                  _TopBar(user: _user, onSignOut: _signOut),
                  Expanded(
                    child: RefreshIndicator(
                      color: Pond.teal,
                      onRefresh: _refresh,
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
                        children: [
                          const Text('Your patterns', style: headingStyle),
                          const SizedBox(height: 6),
                          Text(
                            noOrphan(words.intro),
                            style: TextStyle(
                              fontSize: 16,
                              height: 1.45,
                              fontWeight: FontWeight.w600,
                              color: Pond.darkGreen.withValues(alpha: 0.72),
                            ),
                          ),
                          const SizedBox(height: 22),
                          FadeSlideIn(
                            child: _NewPatternCard(
                              title: words.newTitle,
                              detail: words.newDetail,
                              onTap: _newPattern,
                            ),
                          ),
                          const SizedBox(height: 12),
                          FadeSlideIn(
                            delay: const Duration(milliseconds: 80),
                            child: _SampleCard(
                              onTap: () => _open(
                                StepBuilderScreen(
                                  initialPattern: buildDummyPattern(),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 30),
                          Row(
                            children: [
                              const Text(
                                'Saved',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: Pond.darkGreen,
                                ),
                              ),
                              if (patterns != null && patterns.isNotEmpty) ...[
                                const SizedBox(width: 8),
                                _CountPill(patterns.length),
                              ],
                            ],
                          ),
                          const SizedBox(height: 12),
                          if (_error != null)
                            _Notice(
                              icon: Icons.cloud_off_rounded,
                              text: _error!,
                              tone: Pond.rose,
                            )
                          else if (patterns == null)
                            const Padding(
                              padding: EdgeInsets.all(28),
                              child: Center(
                                child: CircularProgressIndicator(
                                  color: Pond.teal,
                                ),
                              ),
                            )
                          else if (patterns.isEmpty)
                            const _Notice(
                              icon: Icons.bookmark_border_rounded,
                              text: 'Nothing saved yet. Start a pattern above, or open the sample and save it.',
                              tone: Pond.moss,
                            )
                          else
                            for (final (i, p) in patterns.indexed)
                              FadeSlideIn(
                                delay: Duration(
                                  milliseconds: 120 + 40 * i.clamp(0, 8),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: _PatternCard(
                                    pattern: p,
                                    onTap: () => _open(
                                      StepBuilderScreen(patternId: p.id),
                                    ),
                                  ),
                                ),
                              ),
                        ],
                      ),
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
}

/// Logo and name on the left, account menu on the right.
class _TopBar extends StatelessWidget {
  final User? user;
  final VoidCallback onSignOut;
  const _TopBar({required this.user, required this.onSignOut});

  @override
  Widget build(BuildContext context) {
    final email = user?.email;
    final guest = user == null || user!.isAnonymous || email == null;
    final initial = (!guest && email.isNotEmpty)
        ? email[0].toUpperCase()
        : null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 12, 0),
      child: Row(
        children: [
          Image.asset(
            'assets/images/frogless_logo.png',
            width: 40,
            excludeFromSemantics: true,
          ),
          const SizedBox(width: 8),
          const Wordmark(width: 72),
          const Spacer(),
          PopupMenuButton<void>(
            tooltip: 'Account',
            position: PopupMenuPosition.under,
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: _cardEdge),
            ),
            itemBuilder: (_) => [
              PopupMenuItem<void>(
                enabled: false,
                child: Text(
                  guest ? 'Looking around as a guest' : 'Signed in as $email',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Pond.darkGreen.withValues(alpha: 0.65),
                  ),
                ),
              ),
              const PopupMenuDivider(),
              PopupMenuItem<void>(
                onTap: onSignOut,
                child: const Row(
                  children: [
                    Icon(Icons.logout_rounded, size: 20, color: Pond.darkGreen),
                    SizedBox(width: 10),
                    Text(
                      'Sign out',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Pond.darkGreen,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            child: Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Pond.moss.withValues(alpha: 0.22),
                shape: BoxShape.circle,
              ),
              child: initial == null
                  ? const Icon(
                      Icons.person_outline_rounded,
                      color: Pond.darkGreen,
                      size: 22,
                    )
                  : Text(
                      initial,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Pond.darkGreen,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The main action: dark green, like the buttons on the intro.
class _NewPatternCard extends StatelessWidget {
  final String title;
  final String detail;
  final VoidCallback onTap;
  const _NewPatternCard({
    required this.title,
    required this.detail,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Squish(
      child: Material(
        color: Pond.darkGreen,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 16, 18),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: const BoxDecoration(
                    color: Pond.beige,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.add_rounded,
                    color: Pond.darkGreen,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: Pond.beige,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        noOrphan(detail),
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.35,
                          fontWeight: FontWeight.w600,
                          color: Pond.beige.withValues(alpha: 0.75),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.arrow_forward_rounded, color: Pond.beige),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SampleCard extends StatelessWidget {
  final VoidCallback onTap;
  const _SampleCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Squish(
      child: Material(
        color: Pond.beige,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: Pond.moss.withValues(alpha: 0.35)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
            child: Row(
              children: [
                const YarnMark(size: 64),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Try the sample sphere',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: Pond.darkGreen,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        noOrphan(
                          'Three rounds: 6, 12 and 18 stitches, worsted on a 3.5 mm hook.',
                        ),
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.35,
                          fontWeight: FontWeight.w600,
                          color: Pond.darkGreen.withValues(alpha: 0.65),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.chevron_right_rounded,
                  color: Pond.darkGreen.withValues(alpha: 0.6),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PatternCard extends StatelessWidget {
  final PatternSummary pattern;
  final VoidCallback onTap;
  const _PatternCard({required this.pattern, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = pattern;
    final name = p.name.trim();
    return Squish(
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: _cardEdge, width: 1.5),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
            child: Row(
              children: [
                // First letter of the name, like a label on a project bag.
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Pond.moss.withValues(alpha: 0.18),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    name.isEmpty ? '?' : name.characters.first.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Pond.darkGreen,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: Pond.darkGreen,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${yarnLabel(p.yarnWeightCategory)} · ${hookLabel(p.hookSizeMm)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: Pond.darkGreen.withValues(alpha: 0.65),
                        ),
                      ),
                    ],
                  ),
                ),
                if (p.createdAt != null) ...[
                  const SizedBox(width: 8),
                  Text(
                    shortDate(p.createdAt),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Pond.darkGreen.withValues(alpha: 0.5),
                    ),
                  ),
                ],
                const SizedBox(width: 4),
                Icon(
                  Icons.chevron_right_rounded,
                  color: Pond.darkGreen.withValues(alpha: 0.45),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CountPill extends StatelessWidget {
  final int count;
  const _CountPill(this.count);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
    decoration: BoxDecoration(
      color: Pond.moss.withValues(alpha: 0.22),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(
      '$count',
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w800,
        color: Pond.darkGreen,
      ),
    ),
  );
}

/// A soft message in place of the list: empty, or couldn't load.
class _Notice extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color tone;
  const _Notice({required this.icon, required this.text, required this.tone});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.7),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: _cardEdge, width: 1.5),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: tone, size: 24),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            noOrphan(text),
            style: TextStyle(
              fontSize: 14.5,
              height: 1.4,
              fontWeight: FontWeight.w600,
              color: Pond.darkGreen.withValues(alpha: 0.75),
            ),
          ),
        ),
      ],
    ),
  );
}

class _NewPatternDialog extends StatefulWidget {
  const _NewPatternDialog();

  @override
  State<_NewPatternDialog> createState() => _NewPatternDialogState();
}

class _NewPatternDialogState extends State<_NewPatternDialog> {
  final _name = TextEditingController();
  final _hook = TextEditingController(text: '3.5');
  String _yarn = 'worsted';
  String? _problem;

  @override
  void dispose() {
    _name.dispose();
    _hook.dispose();
    super.dispose();
  }

  void _create() {
    final name = _name.text.trim();
    final hook = double.tryParse(_hook.text.trim());
    if (name.isEmpty) {
      setState(() => _problem = 'Give the pattern a name.');
      return;
    }
    if (hook == null || hook <= 0) {
      setState(() => _problem = 'Hook size must be a number in mm, like 3.5.');
      return;
    }
    Navigator.of(context).pop(
      CrochetPattern(
        id: 'local-${DateTime.now().microsecondsSinceEpoch}',
        name: name,
        hookSizeMm: hook,
        yarnWeightCategory: _yarn,
        rounds: [],
      ),
    );
  }

  InputDecoration _field(String label, {String? hint, String? suffix}) =>
      InputDecoration(
        labelText: label,
        hintText: hint,
        suffixText: suffix,
        filled: true,
        fillColor: Colors.white,
        labelStyle: TextStyle(
          fontWeight: FontWeight.w600,
          color: Pond.darkGreen.withValues(alpha: 0.7),
        ),
        floatingLabelStyle: const TextStyle(
          fontWeight: FontWeight.w700,
          color: Pond.teal,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: _cardEdge, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Pond.teal, width: 2),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Pond.paper,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      title: Text('New pattern', style: headingStyle.copyWith(fontSize: 24)),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _name,
              autofocus: true,
              cursorColor: Pond.teal,
              textCapitalization: TextCapitalization.sentences,
              decoration: _field('Name', hint: 'e.g. Bee body'),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _hook,
              cursorColor: Pond.teal,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: _field('Hook size', suffix: 'mm'),
            ),
            const SizedBox(height: 18),
            const Text(
              'Yarn weight',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: Pond.darkGreen,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final entry in yarnWeightLabels.entries)
                  _YarnChip(
                    label: entry.value,
                    selected: _yarn == entry.key,
                    onTap: () => setState(() => _yarn = entry.key),
                  ),
              ],
            ),
            if (_problem != null) ...[
              const SizedBox(height: 14),
              Text(
                _problem!,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFB0605A), // darker rose, readable on paper
                ),
              ),
            ],
          ],
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(foregroundColor: Pond.darkGreen),
          child: const Text(
            'Cancel',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        FilledButton(
          onPressed: _create,
          style: FilledButton.styleFrom(
            backgroundColor: Pond.darkGreen,
            foregroundColor: Pond.beige,
            minimumSize: const Size(0, 46),
            padding: const EdgeInsets.symmetric(horizontal: 22),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(23),
            ),
            textStyle: const TextStyle(
              fontFamily: bodyFont,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          child: const Text('Create'),
        ),
      ],
    );
  }
}

class _YarnChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _YarnChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? Pond.teal : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? Pond.teal : _cardEdge,
            width: 1.5,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : Pond.darkGreen,
          ),
        ),
      ),
    ),
  );
}
