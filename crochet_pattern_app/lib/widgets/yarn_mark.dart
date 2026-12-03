// The app mark: a ball of yarn drawn with a few arcs, so it needs no image asset.

import 'package:flutter/material.dart';
import '../theme.dart';

class YarnMark extends StatelessWidget {
  final double size;
  const YarnMark({super.key, this.size = 48});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _YarnPainter()),
    );
  }
}

class _YarnPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width * 0.42;

    canvas.drawCircle(c, r, Paint()..color = AppColors.mossSoft);

    final strand = Paint()
      ..color = AppColors.moss
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.045
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(c, r, strand);
    final ball = Rect.fromCircle(center: c, radius: r);
    canvas.save();
    canvas.clipPath(Path()..addOval(ball));
    // Wraps across the ball, like the lines on a globe, at two angles.
    void wraps(double angle, List<double> widths) {
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(angle);
      for (final w in widths) {
        canvas.drawOval(
            Rect.fromCenter(center: Offset.zero, width: r * w, height: r * 2), strand);
      }
      canvas.restore();
    }

    wraps(0.55, [0.7, 1.4]);
    wraps(-0.95, [1.0]);
    canvas.restore();

    // Loose end, in lilac.
    final tail = Paint()
      ..color = AppColors.lilac
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.045
      ..strokeCap = StrokeCap.round;
    final path = Path()
      ..moveTo(c.dx + r * 0.7, c.dy + r * 0.72)
      ..quadraticBezierTo(c.dx + r * 1.15, c.dy + r * 1.15, c.dx + r * 0.75, c.dy + r * 1.18);
    canvas.drawPath(path, tail);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
