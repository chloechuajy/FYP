// First-launch intro: three swipeable cards showing what frogless does, on
// one strip you can swipe back and forth. Then sign-in. Shown once, on first
// launch.

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme.dart';
import '../widgets/brand/intro_illustrations.dart';
import '../widgets/brand/motion.dart';
import '../widgets/brand/paper_background.dart';
import '../widgets/brand/wordmark.dart';

const introSeenKey = 'intro_seen';

class _IntroPage {
  final String title;
  final String body;
  final Widget art;
  const _IntroPage(this.title, this.body, this.art);
}

const _pages = [
  _IntroPage(
    'Write it round by round',
    'Tap stitches, or type a round like (sc,\u00A0inc) × 6. Repeats fold away, so long patterns stay easy to read.',
    RoundsDemo(),
  ),
  _IntroPage(
    'Every count, checked',
    'If a round doesn\'t add up, frogless tells you why and offers a one-tap fix. Less frogging, more hooking.',
    CheckDemo(),
  ),
  _IntroPage(
    'Yarn and size, up front',
    'See roughly how much yarn you need and how big it will be, before you pick up a hook.',
    EstimateDemo(),
  ),
];

class IntroScreen extends StatefulWidget {
  /// Called once the intro is done (or skipped), e.g. to go to sign-in.
  /// Sign-in is pushed on top, so Back returns here.
  final void Function(BuildContext context) onFinished;

  /// Open on the last card (e.g. under sign-in, for Back).
  final bool startAtEnd;
  const IntroScreen({
    super.key,
    required this.onFinished,
    this.startAtEnd = false,
  });

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen> {
  late final _pc = PageController(initialPage: _page);
  late int _page = widget.startAtEnd ? _count - 1 : 0;
  bool _saving = false;

  static final _count = _pages.length;
  bool get _onLast => _page == _count - 1;

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  void _goTo(int page) => _pc.animateToPage(
    page,
    duration: const Duration(milliseconds: 450),
    curve: Curves.easeOutCubic,
  );

  /// Marks the intro as seen and moves on.
  Future<void> _finish() async {
    if (_saving) return;
    _saving = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(introSeenKey, true);
    _saving = false;
    if (mounted) widget.onFinished(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PaperBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                children: [
                  // Top bar: small brand on the left, Skip on the right.
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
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
                        TextButton(
                          onPressed: _finish,
                          style: TextButton.styleFrom(
                            foregroundColor: Pond.darkGreen,
                          ),
                          child: const Text(
                            'Skip',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    // Swipeable with a mouse or trackpad too, not just touch
                    // (Flutter only allows touch by default).
                    child: PageView.builder(
                      scrollBehavior: ScrollConfiguration.of(
                        context,
                      ).copyWith(dragDevices: PointerDeviceKind.values.toSet()),
                      controller: _pc,
                      itemCount: _count,
                      onPageChanged: (i) => setState(() => _page = i),
                      itemBuilder: (_, i) => _PageBody(
                        page: _pages[i],
                        index: i,
                        active: i == _page,
                        controller: _pc,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(28, 0, 24, 20),
                    child: Row(
                      children: [
                        for (var i = 0; i < _count; i++)
                          // Tapping a dot goes to that page.
                          GestureDetector(
                            onTap: () => _goTo(i),
                            behavior: HitTestBehavior.opaque,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 300),
                                curve: Curves.easeOutCubic,
                                margin: const EdgeInsets.only(right: 6),
                                width: i == _page ? 26 : 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: i == _page
                                      ? Pond.teal
                                      : Pond.moss.withValues(alpha: 0.35),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                              ),
                            ),
                          ),
                        const Spacer(),
                        Squish(
                          child: FilledButton(
                            onPressed: _onLast
                                ? _finish
                                : () => _goTo(_page + 1),
                            style: FilledButton.styleFrom(
                              backgroundColor: Pond.darkGreen,
                              foregroundColor: Pond.beige,
                              disabledBackgroundColor: Pond.darkGreen
                                  .withValues(alpha: 0.12),
                              disabledForegroundColor: Pond.darkGreen
                                  .withValues(alpha: 0.4),
                              minimumSize: const Size(0, 52),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(26),
                              ),
                              textStyle: const TextStyle(
                                fontFamily: bodyFont,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            child: AnimatedSize(
                              duration: const Duration(milliseconds: 250),
                              curve: Curves.easeOutCubic,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 200),
                                    child: Text(
                                      _onLast ? 'Get started' : 'Next',
                                      key: ValueKey(_onLast),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  const Icon(
                                    Icons.arrow_forward_rounded,
                                    size: 20,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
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

/// One card. It slides with the page as one piece (nothing moves outside
/// its own page); while swiping, the art shrinks a touch and the words fade. The card is laid out once; only the moving parts
/// follow the swipe.
class _PageBody extends StatelessWidget {
  final _IntroPage page;
  final int index;
  final bool active;
  final PageController controller;
  const _PageBody({
    required this.page,
    required this.index,
    required this.active,
    required this.controller,
  });

  /// -1..1: how far this card is from the middle of the screen.
  double _delta() {
    final current = controller.hasClients && controller.position.haveDimensions
        ? controller.page ?? index.toDouble()
        : index.toDouble();
    return (current - index).clamp(-1.0, 1.0);
  }

  /// Words fade as the card leaves, but not all the way, so the page never
  /// looks empty mid-swipe.
  static double _fade(double d) => 1 - d.abs() * 0.7;

  /// Rebuilds only [child]'s position/opacity as the page is swiped.
  Widget _follow(Widget child, Widget Function(double delta, Widget child) f) =>
      AnimatedBuilder(
        animation: controller,
        child: child,
        builder: (_, child) => f(_delta(), child!),
      );

  @override
  Widget build(BuildContext context) {
    // Centred vertically when there's room; scrolls on very short screens.
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(28, 12, 28, 12),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.maxHeight - 24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _follow(
                // The looping art repaints every frame; keep that to itself.
                RepaintBoundary(
                  child: IllustrationPanel(
                    child: KeyedSubtree(key: ValueKey(active), child: page.art),
                  ),
                ),
                (d, child) =>
                    Transform.scale(scale: 1 - d.abs() * 0.08, child: child),
              ),
              const SizedBox(height: 32),
              _follow(
                Text(noOrphan(page.title), style: headingStyle),
                (d, child) => Opacity(opacity: _fade(d), child: child),
              ),
              const SizedBox(height: 12),
              _follow(
                Text(
                  noOrphan(page.body),
                  style: TextStyle(
                    fontSize: 16,
                    height: 1.5,
                    fontWeight: FontWeight.w600,
                    color: Pond.darkGreen.withValues(alpha: 0.72),
                  ),
                ),
                (d, child) => Opacity(opacity: _fade(d), child: child),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
