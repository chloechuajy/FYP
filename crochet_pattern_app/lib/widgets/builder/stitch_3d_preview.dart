// Interactive 3D Crochet Stitch Preview for a computable CrochetPattern.
// Renders a solid 3D-shaded amigurumi body wrapped in tightly-packed,
// interlocking V-shaped crochet stitches (single V for sc, twin fanning V for
// inc, pinched inverted-Y for dec) with drag-to-rotate, tap-to-inspect any
// individual stitch, and round highlighting.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../builder/round_text.dart';
import '../../models/pattern_models.dart';
import '../../theme.dart';

class Stitch3DPreview extends StatefulWidget {
  final CrochetPattern pattern;
  final int? activeRoundNumber;
  final bool useUkTerms;

  const Stitch3DPreview({
    super.key,
    required this.pattern,
    this.activeRoundNumber,
    this.useUkTerms = false,
  });

  @override
  State<Stitch3DPreview> createState() => _Stitch3DPreviewState();
}

class _StitchNode {
  final int roundNumber;
  final int stitchIndex; // 1-based within the round
  final String abbreviation;
  final int consumes;
  final int produces;
  final double x;
  final double y;
  final double z;
  final double ringRadius;
  final double stitchArcWidth;
  final double stitchHeight;

  const _StitchNode({
    required this.roundNumber,
    required this.stitchIndex,
    required this.abbreviation,
    required this.consumes,
    required this.produces,
    required this.x,
    required this.y,
    required this.z,
    required this.ringRadius,
    required this.stitchArcWidth,
    required this.stitchHeight,
  });
}

class _ProjectedStitch {
  final _StitchNode node;
  final Offset screen;
  final double depth;
  final double widthPx;
  final double heightPx;
  final double facing; // > 0 on front hemisphere

  const _ProjectedStitch({
    required this.node,
    required this.screen,
    required this.depth,
    required this.widthPx,
    required this.heightPx,
    required this.facing,
  });
}

class _Stitch3DPreviewState extends State<Stitch3DPreview> {
  double _yaw = 0.35;
  double _pitch = 0.28;
  int? _highlightRound;
  _StitchNode? _selectedStitch;

  List<_ProjectedStitch> _lastProjected = const [];

  @override
  void initState() {
    super.initState();
    _highlightRound = widget.activeRoundNumber;
  }

  String _term(String abbr) {
    if (!widget.useUkTerms) return abbr;
    return switch (abbr) {
      'sc' => 'dc',
      'hdc' => 'htr',
      'dc' => 'tr',
      'tr' => 'dtr',
      _ => abbr,
    };
  }

  List<_StitchNode> _buildNodes() {
    final rounds = widget.pattern.rounds;
    if (rounds.isEmpty) return const [];

    final expanded = <({int roundNum, List<StitchType> stitches})>[];
    var maxCount = 6;
    for (final round in rounds) {
      final list = <StitchType>[];
      for (final piece in piecesOf(round)) {
        final repeats = piece.isRepeat
            ? (round.groups[piece.groupId]?.repeatCount ?? 1)
            : 1;
        for (var r = 0; r < repeats; r++) {
          for (final block in piece.blocks) {
            for (var c = 0; c < block.repeatCount; c++) {
              list.add(block.stitchType);
            }
          }
        }
      }
      if (list.length > maxCount) maxCount = list.length;
      expanded.add((roundNum: round.roundNumber, stitches: list));
    }

    final nodes = <_StitchNode>[];
    final nRounds = expanded.length;
    final ySpan = (nRounds - 1).clamp(1, 999);
    final totalHeight = (nRounds * 0.25).clamp(0.45, 1.75);
    final rowHeight = nRounds <= 1 ? 0.28 : (totalHeight / ySpan) * 1.08;

    for (var ri = 0; ri < nRounds; ri++) {
      final entry = expanded[ri];
      final count = entry.stitches.length;
      if (count == 0) continue;

      final t = nRounds == 1 ? 0.5 : ri / ySpan;
      final y = (t - 0.5) * totalHeight;
      final radius = (count / maxCount).clamp(0.24, 1.0) * 0.90;
      final arcWidth = (2 * math.pi * radius / count).clamp(0.14, 0.38);

      for (var si = 0; si < count; si++) {
        final st = entry.stitches[si];
        final angle = (si / count) * 2 * math.pi + ri * 0.16;
        final x = math.cos(angle) * radius;
        final z = math.sin(angle) * radius;
        nodes.add(
          _StitchNode(
            roundNumber: entry.roundNum,
            stitchIndex: si + 1,
            abbreviation: st.abbreviation,
            consumes: st.consumes,
            produces: st.produces,
            x: x,
            y: y,
            z: z,
            ringRadius: radius,
            stitchArcWidth: arcWidth,
            stitchHeight: rowHeight * st.heightFactor.clamp(0.85, 1.6),
          ),
        );
      }
    }
    return nodes;
  }

  void _handleTap(Offset localPos) {
    _ProjectedStitch? best;
    var bestDist = 24.0;
    for (final p in _lastProjected.reversed) {
      if (p.facing < -0.1) continue;
      final d = (p.screen - localPos).distance;
      if (d <= math.max(p.widthPx, p.heightPx) * 0.75 + 6 && d < bestDist) {
        bestDist = d;
        best = p;
      }
    }
    if (best != null) {
      setState(() {
        _selectedStitch = best!.node;
        _highlightRound = best.node.roundNumber;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final nodes = _buildNodes();
    final rounds = widget.pattern.rounds;
    final sel = _selectedStitch;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: cardEdge, width: 1.5),
          ),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      sel != null
                          ? 'R${sel.roundNumber} · Stitch #${sel.stitchIndex} · ${_term(sel.abbreviation)}'
                          : _highlightRound != null
                              ? 'Round $_highlightRound highlighted · tap a stitch'
                              : 'Drag to rotate · tap any stitch',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: sel != null
                            ? Pond.teal
                            : Pond.darkGreen.withValues(alpha: 0.62),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => setState(() {
                      _yaw = 0.35;
                      _pitch = 0.28;
                      _selectedStitch = null;
                    }),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Pond.paper,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: cardEdge),
                      ),
                      child: const Text(
                        'Reset',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Pond.darkGreen,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 290,
                width: double.infinity,
                child: nodes.isEmpty
                    ? Center(
                        child: Text(
                          'Add rounds on the Pattern tab to see your 3D stitches.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: Pond.darkGreen.withValues(alpha: 0.5),
                          ),
                        ),
                      )
                    : GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onPanUpdate: (d) {
                          setState(() {
                            _yaw += d.delta.dx * 0.012;
                            _pitch = (_pitch + d.delta.dy * 0.012).clamp(
                              -1.05,
                              1.05,
                            );
                          });
                        },
                        onTapUp: (d) => _handleTap(d.localPosition),
                        child: CustomPaint(
                          painter: _CrochetMeshPainter(
                            nodes: nodes,
                            yaw: _yaw,
                            pitch: _pitch,
                            highlightRound: _highlightRound,
                            selectedStitch: _selectedStitch,
                            onProjected: (list) => _lastProjected = list,
                          ),
                        ),
                      ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _LegendDot(
                    color: const Color(0xFFD5CEB0),
                    label: _term('sc'),
                  ),
                  const SizedBox(width: 18),
                  const _LegendDot(color: AppColors.moss, label: 'inc'),
                  const SizedBox(width: 18),
                  const _LegendDot(color: AppColors.rose, label: 'dec'),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (rounds.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: cardEdge, width: 1.5),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Highlight round',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: Pond.darkGreen.withValues(alpha: 0.58),
                  ),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _RoundPickChip(
                        label: 'All',
                        selected: _highlightRound == null,
                        onTap: () => setState(() {
                          _highlightRound = null;
                          _selectedStitch = null;
                        }),
                      ),
                      for (final r in rounds) ...[
                        const SizedBox(width: 6),
                        _RoundPickChip(
                          label: 'R${r.roundNumber}',
                          selected: _highlightRound == r.roundNumber,
                          onTap: () => setState(() {
                            _highlightRound = r.roundNumber;
                            _selectedStitch = null;
                          }),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _CrochetMeshPainter extends CustomPainter {
  final List<_StitchNode> nodes;
  final double yaw;
  final double pitch;
  final int? highlightRound;
  final _StitchNode? selectedStitch;
  final ValueChanged<List<_ProjectedStitch>> onProjected;

  const _CrochetMeshPainter({
    required this.nodes,
    required this.yaw,
    required this.pitch,
    required this.highlightRound,
    required this.selectedStitch,
    required this.onProjected,
  });

  Color _yarnColor(_StitchNode n) {
    if (n.produces > n.consumes) return AppColors.moss;
    if (n.consumes > n.produces) return AppColors.rose;
    if (n.abbreviation == 'hdc' ||
        n.abbreviation == 'dc' ||
        n.abbreviation == 'tr') {
      return Pond.teal;
    }
    return const Color(0xFFD8D1B5);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final scale = math.min(size.width, size.height) * 0.43;

    final cosY = math.cos(yaw);
    final sinY = math.sin(yaw);
    final cosP = math.cos(pitch);
    final sinP = math.sin(pitch);

    const cameraDist = 3.2;
    final projected = <_ProjectedStitch>[];

    // Group ring extents to paint a solid stuffed core behind the V-stitches.
    final ringBounds = <int, ({double minX, double maxX, double avgY})>{};

    for (final n in nodes) {
      final rx = n.x * cosY - n.z * sinY;
      final rz1 = n.x * sinY + n.z * cosY;
      final ry = n.y * cosP - rz1 * sinP;
      final rz = n.y * sinP + rz1 * cosP;

      final perspective = cameraDist / (cameraDist - rz);
      final sx = cx + rx * scale * perspective;
      final sy = cy + ry * scale * perspective;

      // Normal facing camera (approximate radial outward normal).
      final len = math.sqrt(n.x * n.x + n.z * n.z);
      final nx = len > 0 ? n.x / len : 0.0;
      final nz = len > 0 ? n.z / len : 1.0;
      final rnz = nx * sinY + nz * cosY;
      final facing = rnz * cosP;

      final wPx = (n.stitchArcWidth * scale * perspective).clamp(11.0, 28.0);
      final hPx = (n.stitchHeight * scale * perspective).clamp(12.0, 30.0);

      projected.add(
        _ProjectedStitch(
          node: n,
          screen: Offset(sx, sy),
          depth: rz,
          widthPx: wPx,
          heightPx: hPx,
          facing: facing,
        ),
      );

      final prev = ringBounds[n.roundNumber];
      if (prev == null) {
        ringBounds[n.roundNumber] = (minX: sx, maxX: sx, avgY: sy);
      } else {
        ringBounds[n.roundNumber] = (
          minX: math.min(prev.minX, sx),
          maxX: math.max(prev.maxX, sx),
          avgY: (prev.avgY + sy) / 2,
        );
      }
    }

    // 1. Paint solid shaded yarn body silhouette so it feels stuffed, not hollow.
    final sortedRings = ringBounds.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    if (sortedRings.length >= 2) {
      final leftPts = <Offset>[];
      final rightPts = <Offset>[];
      for (final e in sortedRings) {
        leftPts.add(Offset(e.value.minX - 4, e.value.avgY));
        rightPts.add(Offset(e.value.maxX + 4, e.value.avgY));
      }
      final bodyPath = Path()..moveTo(leftPts.first.dx, leftPts.first.dy);
      for (var i = 1; i < leftPts.length; i++) {
        bodyPath.lineTo(leftPts[i].dx, leftPts[i].dy);
      }
      for (var i = rightPts.length - 1; i >= 0; i--) {
        bodyPath.lineTo(rightPts[i].dx, rightPts[i].dy);
      }
      bodyPath.close();

      canvas.drawPath(
        bodyPath,
        Paint()
          ..shader = const RadialGradient(
            center: Alignment(-0.3, -0.35),
            radius: 0.9,
            colors: [Color(0xFFF3EFE0), Color(0xFFD5CEB0), Color(0xFF9C9578)],
          ).createShader(bodyPath.getBounds()),
      );
    }

    // 2. Depth-sort stitches farthest to nearest and draw real V-shaped loops.
    projected.sort((a, b) => a.depth.compareTo(b.depth));
    onProjected(projected);

    for (final p in projected) {
      // Skip back-facing stitches behind the stuffed core.
      if (p.facing < -0.18) continue;

      final n = p.node;
      final isSelected = selectedStitch != null &&
          selectedStitch!.roundNumber == n.roundNumber &&
          selectedStitch!.stitchIndex == n.stitchIndex;
      final isHi = highlightRound == null || n.roundNumber == highlightRound;

      // Foreshorten width smoothly near the silhouette edge for true 3D wrap.
      final wrapScale = p.facing.clamp(0.28, 1.0);
      final w = p.widthPx * wrapScale;
      final h = p.heightPx;

      final base = _yarnColor(n);
      final shadeFactor = (0.55 + 0.45 * p.facing).clamp(0.45, 1.0);
      final shaded = Color.lerp(Pond.darkGreen, base, shadeFactor)!;
      final highlight = Color.lerp(base, Colors.white, 0.48)!;
      final alpha = isSelected
          ? 1.0
          : isHi
              ? 0.98
              : 0.34;

      _drawVStitch(
        canvas,
        center: p.screen,
        w: w,
        h: h,
        base: shaded.withValues(alpha: alpha),
        highlight: highlight.withValues(alpha: alpha * 0.85),
        shadow: Pond.darkGreen.withValues(alpha: alpha * 0.32),
        isInc: n.produces > n.consumes,
        isDec: n.consumes > n.produces,
        selected: isSelected,
      );
    }
  }

  /// Draws a single realistic braided crochet stitch:
  /// - sc: interlocking V-legs (\/) + top chain loop
  /// - inc: twin fanning V-legs (\/\/) sharing one base
  /// - dec: pinched inverted-Y legs (/\) closing two loops into one
  void _drawVStitch(
    Canvas canvas, {
    required Offset center,
    required double w,
    required double h,
    required Color base,
    required Color highlight,
    required Color shadow,
    required bool isInc,
    required bool isDec,
    required bool selected,
  }) {
    final strokeW = (w * 0.34).clamp(2.6, 6.2);
    final halfW = w * 0.46;
    final halfH = h * 0.46;

    void drawYarnStrand(Offset a, Offset b) {
      // Soft under-shadow for yarn depth
      canvas.drawLine(
        a.translate(0, 1.2),
        b.translate(0, 1.2),
        Paint()
          ..color = shadow
          ..strokeWidth = strokeW + 1.0
          ..strokeCap = StrokeCap.round,
      );
      // Main yarn ply
      canvas.drawLine(
        a,
        b,
        Paint()
          ..color = base
          ..strokeWidth = strokeW
          ..strokeCap = StrokeCap.round,
      );
      // Specular yarn fiber highlight
      canvas.drawLine(
        a.translate(-0.5, -0.6),
        b.translate(-0.5, -0.6),
        Paint()
          ..color = highlight
          ..strokeWidth = strokeW * 0.35
          ..strokeCap = StrokeCap.round,
      );
    }

    if (isInc) {
      // Twin V fanning out from a shared bottom loop
      final basePt = Offset(center.dx, center.dy + halfH);
      drawYarnStrand(
        Offset(center.dx - halfW * 1.05, center.dy - halfH * 0.7),
        basePt,
      );
      drawYarnStrand(
        Offset(center.dx, center.dy - halfH * 0.85),
        basePt,
      );
      drawYarnStrand(
        Offset(center.dx + halfW * 1.05, center.dy - halfH * 0.7),
        basePt,
      );
    } else if (isDec) {
      // Two bottom legs converging into one top loop (inverted Y)
      final topPt = Offset(center.dx, center.dy - halfH * 0.75);
      drawYarnStrand(
        Offset(center.dx - halfW * 0.9, center.dy + halfH),
        topPt,
      );
      drawYarnStrand(
        Offset(center.dx + halfW * 0.9, center.dy + halfH),
        topPt,
      );
    } else {
      // Classic single-crochet V-stitch: two overlapping angled yarn legs
      final bottom = Offset(center.dx, center.dy + halfH);
      drawYarnStrand(
        Offset(center.dx - halfW * 0.78, center.dy - halfH * 0.65),
        bottom,
      );
      drawYarnStrand(
        Offset(center.dx + halfW * 0.78, center.dy - halfH * 0.65),
        bottom,
      );
    }

    // Horizontal top head-loop bar connecting across the stitch crown
    drawYarnStrand(
      Offset(center.dx - halfW * 0.82, center.dy - halfH * 0.78),
      Offset(center.dx + halfW * 0.82, center.dy - halfH * 0.78),
    );

    if (selected) {
      canvas.drawCircle(
        center,
        math.max(w, h) * 0.62,
        Paint()
          ..color = Pond.darkGreen
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CrochetMeshPainter old) =>
      old.yaw != yaw ||
      old.pitch != pitch ||
      old.highlightRound != highlightRound ||
      old.selectedStitch != selectedStitch ||
      old.nodes.length != nodes.length;
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: Pond.darkGreen.withValues(alpha: 0.7),
          ),
        ),
      ],
    );
  }
}

class _RoundPickChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _RoundPickChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? Pond.darkGreen : Pond.paper,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? Pond.darkGreen : cardEdge,
            width: 1.2,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: selected ? Pond.beige : Pond.darkGreen,
          ),
        ),
      ),
    );
  }
}
