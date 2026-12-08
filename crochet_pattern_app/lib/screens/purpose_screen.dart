// "What brings you to frogless?": one quick question at the end of the intro
// strip, before sign-in, plus an optional skill level. Answers are kept on
// the device so the app can set itself up around them later.

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme.dart';
import '../widgets/brand/motion.dart';

const purposeKey = 'purpose';
const skillKey = 'skill';

enum Purpose {
  write(
    'Writing my own patterns',
    'Build it round by round, with every count kept right.',
    Icons.edit_note_rounded,
  ),
  check(
    'Checking a pattern',
    'Catch rounds that don\'t add up before you crochet them.',
    Icons.fact_check_outlined,
  ),
  plan(
    'Planning yarn and size',
    'Know how much yarn to get and how big it will be.',
    Icons.straighten_rounded,
  );

  final String title;
  final String detail;
  final IconData icon;
  const Purpose(this.title, this.detail, this.icon);
}

enum Skill {
  newbie('Just started'),
  some('A year or two'),
  confident('Years');

  final String label;
  const Skill(this.label);
}

/// What the person told us, if anything. Both are null if they skipped.
Future<({Purpose? purpose, Skill? skill})> loadOnboardingAnswers() async {
  final prefs = await SharedPreferences.getInstance();
  Purpose? purpose;
  Skill? skill;
  for (final p in Purpose.values) {
    if (p.name == prefs.getString(purposeKey)) purpose = p;
  }
  for (final s in Skill.values) {
    if (s.name == prefs.getString(skillKey)) skill = s;
  }
  return (purpose: purpose, skill: skill);
}

/// The question itself: the last page of the intro strip. The intro keeps
/// the answers and owns Skip and Continue.
class PurposeStep extends StatefulWidget {
  final Purpose? purpose;
  final Skill? skill;
  final ValueChanged<Purpose> onPurpose;
  final ValueChanged<Skill?> onSkill;
  const PurposeStep({
    super.key,
    required this.purpose,
    required this.skill,
    required this.onPurpose,
    required this.onSkill,
  });

  @override
  State<PurposeStep> createState() => _PurposeStepState();
}

class _PurposeStepState extends State<PurposeStep> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Picking a purpose reveals the skill question below; once it has grown in,
  /// scroll so it's on screen (it can sit below the fold on small phones).
  @override
  void didUpdateWidget(PurposeStep old) {
    super.didUpdateWidget(old);
    if (old.purpose != null || widget.purpose == null) return;
    Future.delayed(const Duration(milliseconds: 320), () {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final purpose = widget.purpose, skill = widget.skill;
    // Centred vertically when there's room; scrolls when the skill question
    // doesn't fit (small phones).
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(28, 12, 28, 12),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.maxHeight - 24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                noOrphan('What brings you to frogless?'),
                style: headingStyle,
              ),
              const SizedBox(height: 8),
              Text(
                noOrphan(
                  'Pick the one that fits best. We\'ll set things up around it.',
                ),
                style: TextStyle(
                  fontSize: 16,
                  height: 1.45,
                  fontWeight: FontWeight.w600,
                  color: Pond.darkGreen.withValues(alpha: 0.72),
                ),
              ),
              const SizedBox(height: 20),
              for (final p in Purpose.values)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _PurposeCard(
                    purpose: p,
                    selected: purpose == p,
                    onTap: () => widget.onPurpose(p),
                  ),
                ),
              // The skill question only appears once a purpose is picked.
              AnimatedSize(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: purpose == null
                    ? const SizedBox(width: double.infinity)
                    : FadeSlideIn(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                noOrphan(
                                  'How long have you been crocheting? (optional)',
                                ),
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: Pond.darkGreen.withValues(alpha: 0.8),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final s in Skill.values)
                                    _SkillChip(
                                      label: s.label,
                                      selected: skill == s,
                                      onTap: () =>
                                          widget.onSkill(skill == s ? null : s),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PurposeCard extends StatelessWidget {
  final Purpose purpose;
  final bool selected;
  final VoidCallback onTap;
  const _PurposeCard({
    required this.purpose,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Squish(
      child: Semantics(
        button: true,
        selected: selected,
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            decoration: BoxDecoration(
              color: selected ? Pond.beige : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: selected ? Pond.teal : const Color(0x260A3323),
                width: selected ? 2 : 1.5,
              ),
            ),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: selected
                        ? Pond.teal
                        : Pond.moss.withValues(alpha: 0.18),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    purpose.icon,
                    color: selected ? Colors.white : Pond.darkGreen,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        noOrphan(purpose.title),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: Pond.darkGreen,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        noOrphan(purpose.detail),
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
                AnimatedScale(
                  scale: selected ? 1 : 0,
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutBack,
                  child: const Icon(
                    Icons.check_circle_rounded,
                    color: Pond.teal,
                    size: 24,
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

class _SkillChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _SkillChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Squish(
      child: Semantics(
        button: true,
        selected: selected,
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: selected ? Pond.teal : Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: selected ? Pond.teal : const Color(0x260A3323),
                width: 1.5,
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : Pond.darkGreen,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
