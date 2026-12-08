// An off-white page with a very faint knitted texture: columns of "v" stitches,
// each made of two leaf-shaped loops, like a close-up of white yarn.
// Slightly stronger in the middle, softer towards the edges.
// Used behind the intro and login.
//
// The stitches repeat exactly, so a small tile is drawn once and then
// repeated across the page. Drawing every stitch each time was thousands of
// shapes, redone whenever the page changed size (e.g. the keyboard opening).

import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../theme.dart';

class PaperBackground extends StatelessWidget {
  final Widget child;
  const PaperBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return DecoratedBox(
      decoration: const BoxDecoration(color: Pond.paper),
      child: Stack(
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(painter: _KnitTexturePainter(dpr)),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class _KnitTexturePainter extends CustomPainter {
  final double dpr;
  const _KnitTexturePainter(this.dpr);

  static const _colW = 16.0; // width of one column of stitches
  static const _rowH = 13.0; // distance between rows
  static const _tileCols = 2, _tileRows = 2;
  static const _shadow = Color(
    0xFF5E5A52,
  ); // warm grey, like shade between yarn loops

  /// One tile per screen density, made once and kept.
  static final _tiles = <double, ui.Image>{};

  static ui.Image _tile(double dpr) => _tiles[dpr] ??= _drawTile(dpr);

  static ui.Image _drawTile(double dpr) {
    const tw = _colW * _tileCols, th = _rowH * _tileRows;
    final pw = (tw * dpr).round(), ph = (th * dpr).round();
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..scale(pw / tw, ph / th)
      ..clipRect(const Rect.fromLTWH(0, 0, tw, th))
      ..drawPaint(Paint()..color = Pond.paper);

    // Loops are solid (the page colour) so each row hides what's behind it,
    // with a faint grey edge where one loop meets the next.
    final loopFill = Paint()..color = Pond.paper;
    final groove = Paint()
      ..color = _shadow.withValues(alpha: 0.11)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;
    final ply = Paint()
      ..color = _shadow.withValues(alpha: 0.045)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7;

    // One loop: a leaf with pointed ends, standing upright before it's tilted.
    const w = _colW * 0.52, h = _rowH * 1.55;
    final loop = Path()
      ..moveTo(0, h / 2)
      ..quadraticBezierTo(-w, 0, 0, -h / 2)
      ..quadraticBezierTo(w, 0, 0, h / 2)
      ..close();

    // Draw a margin of stitches around the tile too, so loops that cross its
    // edges are cut exactly where the next tile carries on.
    // Bottom row first: each row up covers the tops of the row below,
    // which is how the "v"s stack in real knitting.
    for (var r = _tileRows + 2; r >= -2; r--) {
      final y = r * _rowH;
      for (var c = -2; c <= _tileCols + 2; c++) {
        final x = c * _colW;
        for (final side in const [-1.0, 1.0]) {
          canvas
            ..save()
            ..translate(x + _colW / 2 + side * _colW * 0.2, y + _rowH / 2)
            ..rotate(side * 0.42) // tops lean out, bottoms meet: a "v"
            ..drawPath(loop, loopFill)
            ..drawPath(loop, groove)
            // The twist of the yarn: a short line down the middle of the loop.
            ..drawLine(Offset(0, -h * 0.3), Offset(0, h * 0.3), ply)
            ..restore();
        }
      }
    }
    return recorder.endRecording().toImageSync(pw, ph);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final tile = _tile(dpr);
    const tw = _colW * _tileCols, th = _rowH * _tileRows;
    // Keep a column centred on the page, as before.
    final matrix = Matrix4.identity()
      ..translateByDouble((size.width / 2) % _colW, 0, 0, 1)
      ..scaleByDouble(tw / tile.width, th / tile.height, 1, 1);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = ImageShader(
          tile,
          TileMode.repeated,
          TileMode.repeated,
          matrix.storage,
          filterQuality: FilterQuality.medium,
        ),
    );

    // Soften towards the edges: full strength in the middle, about a third at
    // the sides, by laying more of the plain page colour over the edges.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -0.1),
          radius: 1.1,
          colors: [Pond.paper.withAlpha(0), Pond.paper.withAlpha(0xAA)],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_KnitTexturePainter old) => old.dpr != dpr;
}
