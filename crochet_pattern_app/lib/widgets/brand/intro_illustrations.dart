// Looping animations for the three intro cards. They act out the app on a
// tiny scale: rounds appearing, a broken round being fixed, yarn and size
// being estimated.

import 'dart:math';

import 'package:flutter/material.dart';

import '../../theme.dart';
import 'motion.dart';

/// Darker rose for text: the palette rose is too light to read on white.
const _roseInk = Color(0xFFB0605A);

/// The soft panel each illustration sits on.
class IllustrationPanel extends StatelessWidget {
  final Widget child;
  const IllustrationPanel({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Container(
    height: 280,
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Pond.beige.withValues(alpha: 0.75),
      borderRadius: BorderRadius.circular(28),
      border: Border.all(color: Pond.moss.withValues(alpha: 0.25)),
    ),
    child: Center(child: child),
  );
}

// ── 1. Rounds appear one by one ────────────────────────────────────────────

class RoundsDemo extends StatefulWidget {
  const RoundsDemo({super.key});
  @override
  State<RoundsDemo> createState() => _RoundsDemoState();
}

class _RoundsDemoState extends State<RoundsDemo> with SingleTickerProviderStateMixin, LoopClock {
  @override
  Duration get loopLength => const Duration(milliseconds: 5200);
  @override
  double get stillAt => 0.8;

  static const _rows = [('1', 'magic ring, 6 sc', '6'), ('2', 'inc × 6', '12'), ('3', '(sc, inc) × 6', '18')];

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: clock,
    builder: (_, _) {
      final t = clock.value;
      final out = 1 - phase(t, 0.92, 1.0);
      return Opacity(
        opacity: out,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < _rows.length; i++)
              _appear(phase(t, 0.06 + i * 0.18, 0.24 + i * 0.18), _row(_rows[i], last: i == 2 && t > 0.62)),
          ],
        ),
      );
    },
  );

  Widget _appear(double v, Widget child) => Opacity(
    opacity: v,
    child: Transform.translate(
      offset: Offset(0, (1 - v) * 14),
      child: Transform.scale(scale: 0.94 + 0.06 * v, child: child),
    ),
  );

  Widget _row((String, String, String) r, {required bool last}) => Container(
    margin: const EdgeInsets.symmetric(vertical: 5),
    padding: const EdgeInsets.fromLTRB(8, 8, 14, 8),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: last ? Pond.teal : Pond.moss.withValues(alpha: 0.35), width: last ? 2 : 1),
    ),
    child: Row(
      children: [
        CircleAvatar(
          radius: 13,
          backgroundColor: Pond.moss,
          child: Text(
            r.$1,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            r.$2,
            style: const TextStyle(fontWeight: FontWeight.w700, color: Pond.darkGreen, fontSize: 15),
          ),
        ),
        Text(
          r.$3,
          style: const TextStyle(fontWeight: FontWeight.w800, color: Pond.teal, fontSize: 17),
        ),
      ],
    ),
  );
}

// ── 2. A broken round gets fixed ───────────────────────────────────────────

class CheckDemo extends StatefulWidget {
  const CheckDemo({super.key});
  @override
  State<CheckDemo> createState() => _CheckDemoState();
}

class _CheckDemoState extends State<CheckDemo> with SingleTickerProviderStateMixin, LoopClock {
  @override
  Duration get loopLength => const Duration(milliseconds: 5000);
  @override
  double get stillAt => 0.3;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: clock,
    builder: (_, _) {
      final t = clock.value;
      final fixed = t > 0.5 && t < 0.96;
      final tap = phase(t, 0.4, 0.52, Curves.easeOut);
      final tick = phase(t, 0.52, 0.72, Curves.elasticOut);
      final shake = t > 0.08 && t < 0.2 ? sin((t - 0.08) / 0.12 * pi * 6) * 4 * (1 - (t - 0.08) / 0.12) : 0.0;
      final bad = fixed ? Pond.moss : _roseInk;

      return Transform.translate(
        offset: Offset(shake, 0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              padding: const EdgeInsets.fromLTRB(10, 12, 14, 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: bad, width: 2),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 13,
                        backgroundColor: bad,
                        child: const Text(
                          '4',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        fixed ? '18 sc' : '20 sc',
                        style: const TextStyle(fontWeight: FontWeight.w700, color: Pond.darkGreen, fontSize: 15),
                      ),
                      const Spacer(),
                      Text(
                        '18 → ',
                        style: TextStyle(color: Pond.darkGreen.withValues(alpha: 0.55), fontWeight: FontWeight.w600),
                      ),
                      Text(
                        fixed ? '18' : '20',
                        style: TextStyle(color: bad, fontWeight: FontWeight.w800, fontSize: 17),
                      ),
                      if (fixed) ...[
                        const SizedBox(width: 6),
                        Transform.scale(
                          scale: tick,
                          child: const Icon(Icons.check_circle, color: Pond.moss, size: 20),
                        ),
                      ],
                    ],
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeOutCubic,
                    child: fixed
                        ? const SizedBox(width: double.infinity)
                        : const Padding(
                            padding: EdgeInsets.only(top: 8, left: 2),
                            child: Text(
                              'Works into 20, but round 3 only makes 18.',
                              style: TextStyle(color: _roseInk, fontWeight: FontWeight.w600, fontSize: 12.5),
                            ),
                          ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 44,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 250),
                opacity: fixed ? 0 : 1,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Transform.scale(
                        scale: t < 0.4 ? 1 + 0.035 * wave(t * 6) : 1 - 0.06 * sin(tap * pi),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          decoration: BoxDecoration(color: Pond.rose, borderRadius: BorderRadius.circular(22)),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.auto_fix_high, size: 18, color: Colors.white),
                              SizedBox(width: 8),
                              Text(
                                'Take 2 off the end',
                                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    // The "tap" ripple.
                    if (tap > 0 && tap < 1)
                      IgnorePointer(
                        child: Container(
                          width: 20 + 60 * tap,
                          height: 20 + 60 * tap,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withValues(alpha: 0.5 * (1 - tap)),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

// ── 3. Yarn and size being worked out ──────────────────────────────────────

class EstimateDemo extends StatefulWidget {
  const EstimateDemo({super.key});
  @override
  State<EstimateDemo> createState() => _EstimateDemoState();
}

class _EstimateDemoState extends State<EstimateDemo> with SingleTickerProviderStateMixin, LoopClock {
  @override
  Duration get loopLength => const Duration(milliseconds: 5200);
  @override
  double get stillAt => 0.85;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: clock,
    builder: (_, _) {
      final t = clock.value;
      final out = 1 - phase(t, 0.93, 1.0);
      final yarn = phase(t, 0.05, 0.6);
      final size = phase(t, 0.3, 0.75);
      return Opacity(
        opacity: out,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 92,
              child: Stack(
                children: [
                  // The strand pulls out from behind the ball.
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _StrandPainter(unwound: yarn, spin: t),
                    ),
                  ),
                  // The hand-drawn ball, rocking a little as the strand pulls.
                  Positioned(
                    left: _ballCenter.dx - _ballRadius,
                    top: _ballCenter.dy - _ballRadius,
                    width: _ballRadius * 2,
                    height: _ballRadius * 2,
                    child: Transform.rotate(
                      angle: sin(t * 2 * pi) * 0.25,
                      child: Image.asset(
                        'assets/images/yarn_ball.png',
                        excludeFromSemantics: true,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _stat(Icons.straighten, 'about ${(18 * yarn).round()} m of yarn', yarn),
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.circle_outlined, color: Pond.teal, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: LayoutBuilder(
                    builder: (_, c) => Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        width: max(8, c.maxWidth * 0.75 * size),
                        height: 8,
                        decoration: BoxDecoration(color: Pond.moss, borderRadius: BorderRadius.circular(4)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Opacity(
                  opacity: size,
                  child: Text(
                    '${(7 * size).toStringAsFixed(0)} cm',
                    style: const TextStyle(fontWeight: FontWeight.w800, color: Pond.darkGreen, fontSize: 15),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );

  Widget _stat(IconData icon, String label, double v) => Row(
    children: [
      Icon(icon, color: Pond.teal, size: 20),
      const SizedBox(width: 10),
      Expanded(
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w800, color: Pond.darkGreen, fontSize: 16),
        ),
      ),
    ],
  );
}

const _ballRadius = 38.0;
const _ballCenter = Offset(_ballRadius + 6, 46);

/// Dark green of the loose strand in the yarn drawing.
const _strandColor = Color(0xFF013423);

/// The wavy strand pulling out to the right of the ball.
class _StrandPainter extends CustomPainter {
  final double unwound;
  final double spin;
  _StrandPainter({required this.unwound, required this.spin});

  @override
  void paint(Canvas canvas, Size size) {
    const r = _ballRadius, c = _ballCenter;
    final end = c.dx + r + (size.width - c.dx - r - 10) * unwound;
    final strand = Path()..moveTo(c.dx + r * 0.7, c.dy + r * 0.6);
    for (var x = c.dx + r * 0.7; x <= end; x += 4) {
      strand.lineTo(
        x,
        c.dy + r * 0.6 + sin((x - c.dx) / 14 + spin * 2 * pi * 2) * 5,
      );
    }
    canvas.drawPath(
      strand,
      Paint()
        ..color = _strandColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_StrandPainter old) =>
      old.unwound != unwound || old.spin != spin;
}
