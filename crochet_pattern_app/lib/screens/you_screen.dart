// "Profile", the third tab (Variation 1): dark-green Maker identity card with
// live library stats (Projects · Pieces · Done), a single calm grouped settings
// sheet (Crochet terms US/UK, Default hook, Default yarn, Stitch guide, Watch
// intro again) using clean Material icons (no emojis), and Sign out below.

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/app_settings.dart';
import '../data/dummy_data.dart';
import '../data/pattern_repository.dart';
import '../data/project_store.dart';
import '../theme.dart';
import '../widgets/brand/motion.dart';
import '../widgets/brand/tab_page_header.dart';
import 'stitch_guide_screen.dart';

const _hookOptions = <double>[2.0, 2.5, 3.0, 3.5, 4.0, 4.5, 5.0, 5.5, 6.0];

class YouScreen extends StatefulWidget {
  final User? user;
  final VoidCallback onReplayIntro;
  final VoidCallback onSignOut;
  final Future<List<PatternSummary>> Function()? loadPatterns;
  final Listenable? changes;

  const YouScreen({
    super.key,
    required this.user,
    required this.onReplayIntro,
    required this.onSignOut,
    this.loadPatterns,
    this.changes,
  });

  @override
  State<YouScreen> createState() => _YouScreenState();
}

class _YouScreenState extends State<YouScreen> {
  final _projectStore = ProjectStore();
  int _projectCount = 0;
  int _pieceCount = 0;
  int _doneCount = 0;

  @override
  void initState() {
    super.initState();
    _loadStats();
    widget.changes?.addListener(_loadStats);
  }

  @override
  void dispose() {
    widget.changes?.removeListener(_loadStats);
    super.dispose();
  }

  Future<void> _loadStats() async {
    final projState = await _projectStore.load();
    List<PatternSummary> patterns = const [];
    try {
      final load = widget.loadPatterns ?? PatternRepository().listPatterns;
      patterns = await load();
    } catch (_) {}

    final includeSnowman = widget.loadPatterns == null;
    final snowPieces = includeSnowman ? buildSnowmanPatterns().length : 0;

    final projects = projState.projects.length + (includeSnowman ? 1 : 0);
    final pieces = patterns.length + snowPieces;

    var done = 0;
    if (includeSnowman &&
        projState.categoryFor(snowmanProjectId) == defaultDoneCategory) {
      done++;
    }
    for (final p in projState.projects) {
      if (projState.categoryFor(p.id) == defaultDoneCategory) done++;
    }
    for (final p in patterns) {
      if (projState.projectIdFor(p.id) != null) continue;
      if (projState.categoryFor(p.id) == defaultDoneCategory) done++;
    }

    if (!mounted) return;
    setState(() {
      _projectCount = projects;
      _pieceCount = pieces;
      _doneCount = done;
    });
  }

  Future<void> _pickDefaultHook() async {
    final current = AppSettings.defaultHookMm.value;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Pond.paper,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Default hook size', style: headingStyle.copyWith(fontSize: 21)),
              const SizedBox(height: 6),
              Text(
                'Pre-filled whenever you start a new pattern.',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Pond.darkGreen.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final mm in _hookOptions)
                    _OptionChip(
                      label: '${mm == mm.roundToDouble() ? mm.toInt() : mm} mm',
                      selected: (mm - current).abs() < 0.01,
                      onTap: () {
                        AppSettings.setDefaultHookMm(mm);
                        Navigator.of(ctx).pop();
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickDefaultYarn() async {
    final current = AppSettings.defaultYarnWeight.value;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Pond.paper,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Default yarn weight', style: headingStyle.copyWith(fontSize: 21)),
              const SizedBox(height: 6),
              Text(
                'Pre-filled whenever you start a new pattern.',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Pond.darkGreen.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final entry in yarnWeightLabels.entries)
                    _OptionChip(
                      label: entry.value,
                      selected: entry.key == current,
                      onTap: () {
                        AppSettings.setDefaultYarnWeight(entry.key);
                        Navigator.of(ctx).pop();
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatHook(double mm) =>
      mm == mm.roundToDouble() ? '${mm.toInt()}.0 mm' : '$mm mm';

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final email = user?.email;
    final guest = user == null || user.isAnonymous || email == null;
    final displayName = guest
        ? 'Guest'
        : email.contains('@')
            ? _capitalize(email.split('@').first)
            : 'Signed in';
    final initial = (!guest && displayName.isNotEmpty)
        ? displayName[0].toUpperCase()
        : null;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              children: [
                const TabPageHeader(title: 'Profile'),
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(
                      20,
                      10,
                      20,
                      MediaQuery.paddingOf(context).bottom + 120,
                    ),
                    children: [
                      // Dark-green Maker Identity + Live Stats Card
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: Pond.darkGreen,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 50,
                                  height: 50,
                                  alignment: Alignment.center,
                                  decoration: const BoxDecoration(
                                    color: Pond.beige,
                                    shape: BoxShape.circle,
                                  ),
                                  child: initial == null
                                      ? const Icon(
                                          Icons.person_outline_rounded,
                                          color: Pond.darkGreen,
                                          size: 26,
                                        )
                                      : Text(
                                          initial,
                                          style: const TextStyle(
                                            fontSize: 21,
                                            fontWeight: FontWeight.w900,
                                            color: Pond.darkGreen,
                                          ),
                                        ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        displayName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w800,
                                          color: Pond.beige,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        guest
                                            ? 'Guest account · saved locally'
                                            : email,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          color: Pond.beige.withValues(
                                            alpha: 0.72,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.only(top: 13),
                              decoration: BoxDecoration(
                                border: Border(
                                  top: BorderSide(
                                    color: Pond.beige.withValues(alpha: 0.14),
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: _StatCell(
                                      value: '$_projectCount',
                                      label: 'Projects',
                                    ),
                                  ),
                                  Container(
                                    width: 1,
                                    height: 30,
                                    color: Pond.beige.withValues(alpha: 0.14),
                                  ),
                                  Expanded(
                                    child: _StatCell(
                                      value: '$_pieceCount',
                                      label: 'Pieces',
                                    ),
                                  ),
                                  Container(
                                    width: 1,
                                    height: 30,
                                    color: Pond.beige.withValues(alpha: 0.14),
                                  ),
                                  Expanded(
                                    child: _StatCell(
                                      value: '$_doneCount',
                                      label: 'Done',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 18),

                      // Single Calm Grouped Settings Sheet (clean icons, zero emojis)
                      Material(
                        color: Colors.white,
                        clipBehavior: Clip.antiAlias,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(22),
                          side: const BorderSide(color: cardEdge, width: 1.5),
                        ),
                        child: Column(
                          children: [
                            // 1. Crochet terms (US | UK)
                            const _TermsRow(),
                            _sheetDivider(),

                            // 2. Default hook
                            ValueListenableBuilder<double>(
                              valueListenable: AppSettings.defaultHookMm,
                              builder: (context, mm, _) => _SheetRow(
                                icon: Icons.straighten_rounded,
                                title: 'Default hook',
                                trailingValue: _formatHook(mm),
                                onTap: _pickDefaultHook,
                              ),
                            ),
                            _sheetDivider(),

                            // 3. Default yarn
                            ValueListenableBuilder<String>(
                              valueListenable: AppSettings.defaultYarnWeight,
                              builder: (context, weight, _) => _SheetRow(
                                icon: Icons.blur_circular_rounded,
                                title: 'Default yarn',
                                trailingValue: yarnLabel(weight),
                                onTap: _pickDefaultYarn,
                              ),
                            ),
                            _sheetDivider(),

                            // 4. Stitch guide
                            _SheetRow(
                              icon: Icons.menu_book_rounded,
                              title: 'Stitch guide',
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const StitchGuideScreen(),
                                ),
                              ),
                            ),
                            _sheetDivider(),

                            // 5. Watch intro again
                            _SheetRow(
                              icon: Icons.auto_stories_outlined,
                              title: 'Watch intro again',
                              onTap: widget.onReplayIntro,
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Quiet rose-outlined Sign out button
                      Squish(
                        child: Material(
                          color: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                            side: BorderSide(
                              color: AppColors.rose.withValues(alpha: 0.35),
                              width: 1.5,
                            ),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(18),
                            onTap: widget.onSignOut,
                            child: const Padding(
                              padding: EdgeInsets.symmetric(vertical: 14),
                              child: Center(
                                child: Text(
                                  'Sign out',
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.rose,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (guest) ...[
                        const SizedBox(height: 8),
                        Text(
                          noOrphan(
                            'A guest can\'t sign back in, so its patterns are left behind.',
                          ),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Pond.darkGreen.withValues(alpha: 0.52),
                          ),
                        ),
                      ],

                      const SizedBox(height: 28),
                      Column(
                        children: [
                          Image.asset(
                            'assets/images/frogless_logo.png',
                            width: 44,
                            excludeFromSemantics: true,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Rip it less. Stitch it right.',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: Pond.darkGreen.withValues(alpha: 0.5),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _sheetDivider() => Divider(
    height: 1,
    thickness: 1,
    indent: 16,
    endIndent: 16,
    color: Pond.darkGreen.withValues(alpha: 0.07),
  );

  String _capitalize(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

class _StatCell extends StatelessWidget {
  final String value;
  final String label;

  const _StatCell({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: const TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w900,
            color: Pond.beige,
          ),
        ),
        const SizedBox(height: 1),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: Pond.beige.withValues(alpha: 0.68),
          ),
        ),
      ],
    );
  }
}

class _TermsRow extends StatelessWidget {
  const _TermsRow();

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: AppSettings.useUkTerms,
      builder: (context, isUk, _) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
          child: Row(
            children: [
              SizedBox(
                width: 24,
                child: Icon(
                  Icons.translate_rounded,
                  size: 20,
                  color: Pond.darkGreen.withValues(alpha: 0.78),
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Crochet terms',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: Pond.darkGreen,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: Pond.paper,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: cardEdge, width: 1.2),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _TermChip(
                      label: 'US',
                      selected: !isUk,
                      onTap: () => AppSettings.setUkTerms(false),
                    ),
                    _TermChip(
                      label: 'UK',
                      selected: isUk,
                      onTap: () => AppSettings.setUkTerms(true),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _TermChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _TermChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? Pond.darkGreen : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: selected
                ? Pond.beige
                : Pond.darkGreen.withValues(alpha: 0.58),
          ),
        ),
      ),
    );
  }
}

class _SheetRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? trailingValue;
  final VoidCallback onTap;

  const _SheetRow({
    required this.icon,
    required this.title,
    this.trailingValue,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        child: Row(
          children: [
            SizedBox(
              width: 24,
              child: Icon(
                icon,
                size: 20,
                color: Pond.darkGreen.withValues(alpha: 0.78),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: Pond.darkGreen,
                ),
              ),
            ),
            if (trailingValue != null) ...[
              Text(
                trailingValue!,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: Pond.teal,
                ),
              ),
              const SizedBox(width: 4),
            ],
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: Pond.darkGreen.withValues(alpha: 0.4),
            ),
          ],
        ),
      ),
    );
  }
}

class _OptionChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _OptionChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? Pond.darkGreen : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? Pond.darkGreen : cardEdge,
            width: 1.5,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            color: selected ? Pond.beige : Pond.darkGreen,
          ),
        ),
      ),
    );
  }
}
