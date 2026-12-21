// "You", the second tab: who's signed in, the stitch guide, the intro
// again, and signing out.

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/app_settings.dart';
import '../theme.dart';
import '../widgets/brand/motion.dart';
import '../widgets/brand/tab_page_header.dart';
import 'stitch_guide_screen.dart';

class YouScreen extends StatelessWidget {
  final User? user;
  final VoidCallback onReplayIntro;
  final VoidCallback onSignOut;
  const YouScreen({
    super.key,
    required this.user,
    required this.onReplayIntro,
    required this.onSignOut,
  });

  @override
  Widget build(BuildContext context) {
    final email = user?.email;
    final guest = user == null || user!.isAnonymous || email == null;
    final initial = (!guest && email.isNotEmpty)
        ? email[0].toUpperCase()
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
                const TabPageHeader(title: 'You'),
                Expanded(
                  child: ListView(
                    // Clear of the floating bar.
                    padding: EdgeInsets.fromLTRB(
                      20,
                      12,
                      20,
                      MediaQuery.paddingOf(context).bottom + 120,
                    ),
                    children: [
                      // Who's signed in.
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Pond.beige,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: Pond.moss.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                          color: Pond.darkGreen,
                          shape: BoxShape.circle,
                        ),
                        child: initial == null
                            ? const Icon(
                                Icons.person_outline_rounded,
                                color: Pond.beige,
                                size: 26,
                              )
                            : Text(
                                initial,
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: Pond.beige,
                                ),
                              ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              guest ? 'Guest' : 'Signed in',
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: Pond.darkGreen,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              guest
                                  ? noOrphan(
                                      'Looking around as a guest. Your patterns stay on this guest account.',
                                    )
                                  : email,
                              maxLines: guest ? 3 : 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                height: 1.35,
                                fontWeight: FontWeight.w600,
                                color: Pond.darkGreen.withValues(alpha: 0.68),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 26),
                const _Label('Settings'),
                const SizedBox(height: 10),
                const _TermsSettingRow(),
                const SizedBox(height: 8),
                _Row(
                  icon: Icons.menu_book_rounded,
                  title: 'Stitch guide',
                  detail: 'Stitches and pattern shorthand, US and UK.',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const StitchGuideScreen(),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                _Row(
                  icon: Icons.auto_stories_outlined,
                  title: 'Watch the intro again',
                  detail: 'The three cards from the start.',
                  onTap: onReplayIntro,
                ),
                const SizedBox(height: 8),
                _Row(
                  icon: Icons.logout_rounded,
                  title: 'Sign out',
                  detail: guest
                      ? 'A guest can\'t sign back in, so its patterns are left behind.'
                      : null,
                  tone: const Color(0xFFB0605A),
                  onTap: onSignOut,
                ),
                const SizedBox(height: 36),
                Column(
                  children: [
                    Image.asset(
                      'assets/images/frogless_logo.png',
                      width: 48,
                      excludeFromSemantics: true,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Rip it less. Stitch it right.',
                      style: TextStyle(
                        fontSize: 13,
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
}

class _Label extends StatelessWidget {
  final String text;
  const _Label(this.text);

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      fontSize: 18,
      fontWeight: FontWeight.w800,
      color: Pond.darkGreen,
    ),
  );
}

/// A tappable white row: icon, title, optional detail, chevron.
class _Row extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? detail;
  final Color tone;
  final VoidCallback onTap;
  const _Row({
    required this.icon,
    required this.title,
    this.detail,
    this.tone = Pond.darkGreen,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Squish(
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: cardEdge, width: 1.5),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: tone == Pond.darkGreen
                        ? Pond.moss.withValues(alpha: 0.18)
                        : tone.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: tone, size: 21),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: tone,
                        ),
                      ),
                      if (detail != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          noOrphan(detail!),
                          style: TextStyle(
                            fontSize: 13.5,
                            height: 1.35,
                            fontWeight: FontWeight.w600,
                            color: Pond.darkGreen.withValues(alpha: 0.65),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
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

class _TermsSettingRow extends StatelessWidget {
  const _TermsSettingRow();

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: AppSettings.useUkTerms,
      builder: (context, ukTerms, _) {
        return Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: cardEdge, width: 1.5),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Pond.moss.withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.translate_rounded,
                  color: Pond.darkGreen,
                  size: 20,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Crochet terms',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: Pond.darkGreen,
                      ),
                    ),
                    Text(
                      ukTerms ? 'UK (dc, htr, tr)' : 'US (sc, hdc, dc)',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Pond.darkGreen.withValues(alpha: 0.62),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: Pond.paper,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: cardEdge, width: 1.2),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _MiniTermPill(
                      label: 'US',
                      selected: !ukTerms,
                      onTap: () => AppSettings.setUkTerms(false),
                    ),
                    const SizedBox(width: 2),
                    _MiniTermPill(
                      label: 'UK',
                      selected: ukTerms,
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

class _MiniTermPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _MiniTermPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? Pond.darkGreen : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            color: selected
                ? Pond.beige
                : Pond.darkGreen.withValues(alpha: 0.6),
          ),
        ),
      ),
    );
  }
}
