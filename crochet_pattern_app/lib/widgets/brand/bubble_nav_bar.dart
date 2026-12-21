// The bottom bar: a floating white bar whose selected tab rises into a white
// bubble resting in a dip in the bar. Switching tabs, the bubble shrinks a
// little and sinks as it glides across, the dip travelling with it, then
// rises with the new icon. A plain action (e.g. "New") sits in the middle.
// Stays still (jumps straight to the new tab) under reduced motion.

import 'dart:math';

import 'package:flutter/material.dart';

import '../../theme.dart';
import 'motion.dart';

class BubbleNavItem {
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  const BubbleNavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
  });
}

class BubbleNavBar extends StatefulWidget {
  /// The tabs, left to right. The middle action goes between the first and
  /// second half.
  final List<BubbleNavItem> items;
  final int selected;
  final ValueChanged<int> onSelect;

  /// Optional action in the middle that isn't a tab (the bubble never stops
  /// there). Omit to let every item in [items] be a full tab.
  final IconData? centerIcon;
  final String? centerLabel;
  final VoidCallback? onCenter;

  const BubbleNavBar({
    super.key,
    required this.items,
    required this.selected,
    required this.onSelect,
    this.centerIcon,
    this.centerLabel,
    this.onCenter,
  });

  /// Height above the safe area: room for the bubble plus the bar.
  static const height = _top + _barHeight + _bottomGap;

  @override
  State<BubbleNavBar> createState() => _BubbleNavBarState();
}

const _top = 30.0; // room above the bar for the bubble
const _barHeight = 70.0;
const _bottomGap = 10.0;
const _side = 16.0;
const _bubbleRadius = 27.0;
const _gap = 5.0; // between the bubble and the dip

class _BubbleNavBarState extends State<BubbleNavBar>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
    value: 1,
  );
  late int _from = widget.selected;

  bool get _hasCenter => widget.onCenter != null;
  int get _slots => widget.items.length + (_hasCenter ? 1 : 0);
  int get _center => _hasCenter ? widget.items.length ~/ 2 : -1;
  int _slotOf(int tab) => (_hasCenter && tab >= _center) ? tab + 1 : tab;
  int _tabOf(int slot) => (_hasCenter && slot > _center) ? slot - 1 : slot;

  @override
  void didUpdateWidget(BubbleNavBar old) {
    super.didUpdateWidget(old);
    if (old.selected != widget.selected) {
      _from = old.selected;
      if (reduceMotion(context)) {
        _c.value = 1;
      } else {
        _c.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return SizedBox(
      height: BubbleNavBar.height + bottom,
      child: LayoutBuilder(
        builder: (context, box) {
          final width = min(box.maxWidth - _side * 2, 420.0);
          final left = (box.maxWidth - width) / 2;
          double slotX(int slot) => left + (slot + 0.5) * width / _slots;

          return AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final t = _c.value;
              final move = Curves.easeOutCubic.transform(t);
              final fromX = slotX(_slotOf(_from));
              final toX = slotX(_slotOf(widget.selected));
              final x = fromX + (toX - fromX) * move;
              // Mid-way the bubble shrinks and sinks, then rises again.
              final dip = sin(pi * t);
              final size = 1 - 0.22 * dip;
              final bubbleY = _top + 2 + dip * 12;
              // The old icon shrinks away, then the new one pops in.
              final showNew = t >= 0.5;
              final iconScale = showNew
                  ? Curves.easeOutBack.transform((t - 0.5) * 2)
                  : 1 - Curves.easeIn.transform(t * 2);
              final tab = showNew ? widget.selected : _from;

              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _BarPainter(
                        left: left,
                        right: left + width,
                        x: x,
                        bubbleY: bubbleY,
                        size: size,
                      ),
                    ),
                  ),
                  for (var slot = 0; slot < _slots; slot++)
                    Positioned(
                      left: slotX(slot) - width / _slots / 2,
                      width: width / _slots,
                      top: _top,
                      height: _barHeight,
                      child: _hasCenter && slot == _center
                          ? _Item(
                              icon: widget.centerIcon!,
                              label: widget.centerLabel!,
                              iconOpacity: 1,
                              selected: false,
                              onTap: widget.onCenter!,
                            )
                          : _Item(
                              icon: widget.items[_tabOf(slot)].icon,
                              label: widget.items[_tabOf(slot)].label,
                              // The selected tab's icon lives in the bubble.
                              iconOpacity: _iconOpacity(slot, t),
                              selected: _tabOf(slot) == widget.selected,
                              onTap: () => widget.onSelect(_tabOf(slot)),
                            ),
                    ),
                  // The bubble's icon, above the bar.
                  Positioned(
                    left: x - _bubbleRadius,
                    top: bubbleY - _bubbleRadius,
                    width: _bubbleRadius * 2,
                    height: _bubbleRadius * 2,
                    child: IgnorePointer(
                      child: Transform.scale(
                        scale: iconScale.clamp(0.0, 1.4) * size,
                        child: Icon(
                          widget.items[tab].selectedIcon,
                          color: Pond.teal,
                          size: 26,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  double _iconOpacity(int slot, double t) {
    final to = _slotOf(widget.selected), from = _slotOf(_from);
    if (slot == to) return 1 - (t * 2.5).clamp(0.0, 1.0); // rises away
    if (slot == from && from != to) return ((t - 0.35) / 0.65).clamp(0.0, 1.0);
    return 1;
  }
}

class _Item extends StatelessWidget {
  final IconData icon;
  final String label;
  final double iconOpacity;
  final bool selected;
  final VoidCallback onTap;
  const _Item({
    required this.icon,
    required this.label,
    required this.iconOpacity,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final grey = Pond.darkGreen.withValues(alpha: 0.42);
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          children: [
            const SizedBox(height: 13),
            Opacity(
              opacity: iconOpacity,
              child: Icon(icon, size: 25, color: grey),
            ),
            const Spacer(),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 160),
              style: TextStyle(
                fontFamily: bodyFont,
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
                color: selected ? Pond.teal : grey,
              ),
              child: Text(label, maxLines: 1),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}

/// The bar with a dip under the bubble, and the bubble itself, each with a
/// soft glow.
class _BarPainter extends CustomPainter {
  final double left;
  final double right;
  final double x; // the bubble's centre
  final double bubbleY;
  final double size; // 1 at rest, smaller while moving

  _BarPainter({
    required this.left,
    required this.right,
    required this.x,
    required this.bubbleY,
    required this.size,
  });

  @override
  void paint(Canvas canvas, Size canvasSize) {
    const top = _top, bottom = _top + _barHeight;
    const corner = _barHeight / 2; // full capsule / pill ends
    final r = _bubbleRadius * size;
    final notch = r + _gap; // radius of the dip
    const shoulder = 14.0; // how round the dip's edges are

    // Each shoulder is a small circle touching the bar's top edge and the
    // dip's circle; find where it sits and where the curves meet.
    final dy = top + shoulder - bubbleY;
    final reach = notch + shoulder;
    final xs = sqrt(max(reach * reach - dy * dy, 0.0));
    final lc = Offset(x - xs, top + shoulder); // left shoulder centre
    final rc = Offset(x + xs, top + shoulder); // right shoulder centre
    final bc = Offset(x, bubbleY);

    double angle(Offset from, Offset to) =>
        atan2(to.dy - from.dy, to.dx - from.dx);

    // The top edge with its dip, drawn wide and then trimmed to the bar's
    // rounded outline, so a dip near either end blends into the corner.
    final bar = Path()
      ..moveTo(left - 200, bottom)
      ..lineTo(left - 200, top)
      ..lineTo(lc.dx, top);
    // Left shoulder: from straight up round to where it meets the dip.
    const lStart = -pi / 2;
    final lEnd = angle(lc, bc);
    bar.arcTo(
      Rect.fromCircle(center: lc, radius: shoulder),
      lStart,
      lEnd - lStart,
      false,
    );
    // The dip, round the underside of the bubble (right to left is
    // anticlockwise on screen, so the sweep is negative).
    final dStart = angle(bc, lc), dEnd = angle(bc, rc);
    bar.arcTo(
      Rect.fromCircle(center: bc, radius: notch),
      dStart,
      dEnd - dStart,
      false,
    );
    // Right shoulder: back up to the top edge.
    final rStart = angle(rc, bc);
    var sweep = -pi / 2 - rStart;
    if (sweep < 0) sweep += 2 * pi;
    bar.arcTo(
      Rect.fromCircle(center: rc, radius: shoulder),
      rStart,
      sweep,
      false,
    );
    bar
      ..lineTo(right + 200, top)
      ..lineTo(right + 200, bottom)
      ..close();
    // Keep the dip inside the bar's rounded ends.
    final shape = Path.combine(
      PathOperation.intersect,
      bar,
      Path()..addRRect(
        RRect.fromLTRBR(
          left,
          top,
          right,
          bottom,
          const Radius.circular(corner),
        ),
      ),
    );

    canvas.drawPath(
      shape.shift(const Offset(0, 4)),
      Paint()
        ..color = Pond.teal.withValues(alpha: 0.10)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );
    canvas.drawPath(shape, Paint()..color = Colors.white);

    // Clean white bubble with no teal glow.
    canvas.drawCircle(bc, r, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_BarPainter old) =>
      old.x != x ||
      old.bubbleY != bubbleY ||
      old.size != size ||
      old.left != left ||
      old.right != right;
}
