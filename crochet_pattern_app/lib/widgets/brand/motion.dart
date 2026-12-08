// Small motion helpers for the intro and login screens. All of them stay
// still when the device asks for reduced motion.

import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

bool reduceMotion(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// Fades and slides [child] up into place after [delay].
class FadeSlideIn extends StatefulWidget {
  final Widget child;
  final Duration delay;
  final double distance;
  const FadeSlideIn({super.key, required this.child, this.delay = Duration.zero, this.distance = 18});

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 560));
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduceMotion(context)) {
      _c.value = 1;
    } else if (_timer == null && _c.value == 0) {
      _timer = Timer(widget.delay, () => mounted ? _c.forward() : null);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curve = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
    return AnimatedBuilder(
      animation: curve,
      child: widget.child,
      builder: (_, child) => Opacity(
        opacity: curve.value,
        child: Transform.translate(offset: Offset(0, (1 - curve.value) * widget.distance), child: child),
      ),
    );
  }
}

/// Pops [child] in with a little overshoot, then lets it float gently up and down.
class PopAndFloat extends StatefulWidget {
  final Widget child;
  const PopAndFloat({super.key, required this.child});

  @override
  State<PopAndFloat> createState() => _PopAndFloatState();
}

class _PopAndFloatState extends State<PopAndFloat> with TickerProviderStateMixin {
  late final _pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  late final _float = AnimationController(vsync: this, duration: const Duration(milliseconds: 2800));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduceMotion(context)) {
      _pop.value = 1;
      _float.stop();
    } else if (!_pop.isAnimating && _pop.value == 0) {
      _pop.forward().then((_) {
        if (mounted) _float.repeat(reverse: true);
      });
    }
  }

  @override
  void dispose() {
    _pop.dispose();
    _float.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pop = CurvedAnimation(parent: _pop, curve: Curves.elasticOut);
    final float = CurvedAnimation(parent: _float, curve: Curves.easeInOutSine);
    return AnimatedBuilder(
      animation: Listenable.merge([pop, float]),
      child: widget.child,
      builder: (_, child) {
        final t = float.value;
        return Transform.translate(
          offset: Offset(0, -6 * t),
          child: Transform.rotate(
            angle: (t - 0.5) * 0.04,
            child: Transform.scale(
              scale: 0.4 + 0.6 * pop.value,
              child: Opacity(opacity: _pop.value.clamp(0, 1), child: child),
            ),
          ),
        );
      },
    );
  }
}

/// Shrinks slightly while pressed, so buttons feel squishy.
class Squish extends StatefulWidget {
  final Widget child;
  const Squish({super.key, required this.child});

  @override
  State<Squish> createState() => _SquishState();
}

class _SquishState extends State<Squish> {
  bool _down = false;

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => setState(() => _down = true),
    onPointerUp: (_) => setState(() => _down = false),
    onPointerCancel: (_) => setState(() => _down = false),
    child: AnimatedScale(
      scale: _down ? 0.96 : 1,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOut,
      child: widget.child,
    ),
  );
}

/// A looping 0→1 clock for illustrations. Frozen at [stillAt] under reduced motion.
mixin LoopClock<T extends StatefulWidget> on State<T>, SingleTickerProviderStateMixin<T> {
  Duration get loopLength;
  double get stillAt => 0.7;
  late final AnimationController clock = AnimationController(vsync: this, duration: loopLength);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduceMotion(context)) {
      clock.stop();
      clock.value = stillAt;
    } else if (!clock.isAnimating) {
      clock.repeat();
    }
  }

  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }

  /// 0→1 progress of [t] within [start]..[end], eased.
  double phase(double t, double start, double end, [Curve curve = Curves.easeOutCubic]) =>
      curve.transform(((t - start) / (end - start)).clamp(0.0, 1.0));

  double wave(double t) => (sin(t * 2 * pi) + 1) / 2;
}
