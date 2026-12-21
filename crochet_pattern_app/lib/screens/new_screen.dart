// "New", the middle tab: three compact creation tiles (Blank, Import, Project)
// and a 6-shape Amigurumi Studio for starting directly from editable rounds.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/dummy_data.dart';
import '../theme.dart';
import '../widgets/brand/motion.dart';
import '../widgets/brand/paper_background.dart';
import '../widgets/brand/tab_page_header.dart';

enum NewChoice { scratch, import, project, sample }

class NewScreen extends StatelessWidget {
  final ValueChanged<NewChoice> onChoose;
  final ValueChanged<StarterShape>? onSelectShape;
  final bool showBack;

  const NewScreen({
    super.key,
    required this.onChoose,
    this.onSelectShape,
    this.showBack = false,
  });

  @override
  Widget build(BuildContext context) {
    final content = SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            children: [
              if (showBack)
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 10, 20, 4),
                  child: SizedBox(
                    height: 46,
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: 'Back',
                          icon: const Icon(
                            Icons.arrow_back_rounded,
                            color: Pond.darkGreen,
                          ),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                        const SizedBox(width: 4),
                        const Text(
                          'New',
                          style: TextStyle(
                            fontFamily: bodyFont,
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                            color: Pond.darkGreen,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                const TabPageHeader(title: 'New'),
              Expanded(
                child: ListView(
                  // Clear of the floating bubble bar.
                  padding: EdgeInsets.fromLTRB(
                    20,
                    14,
                    20,
                    MediaQuery.paddingOf(context).bottom + 40,
                  ),
                  children: [
                      // 3 compact action tiles directly on paper (no white card)
                      Row(
                        children: [
                          Expanded(
                            child: _CompactActionTile(
                              label: 'Blank',
                              icon: Icons.add_rounded,
                              iconBg: Pond.darkGreen,
                              iconColor: Pond.beige,
                              onTap: () => onChoose(NewChoice.scratch),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _CompactActionTile(
                              label: 'Import',
                              icon: Icons.content_paste_go_rounded,
                              iconBg: Pond.teal.withValues(alpha: 0.12),
                              iconColor: Pond.teal,
                              onTap: () => onChoose(NewChoice.import),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _CompactActionTile(
                              label: 'Project',
                              icon: Icons.layers_outlined,
                              iconBg: Pond.beige,
                              iconColor: Pond.darkGreen,
                              onTap: () => onChoose(NewChoice.project),
                            ),
                          ),
                        ],
                      ),

                const SizedBox(height: 24),

                // Start from a shape section header
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Start from a shape',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: Pond.darkGreen,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Editable rounds',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Pond.darkGreen.withValues(alpha: 0.5),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // 2x3 Starter Shape Studio
                Row(
                  children: [
                    Expanded(
                      child: _ShapeCard(
                        title: 'Sphere',
                        subtitle: 'Heads & balls',
                        preview: const _SphereGraphic(),
                        onTap: () => _pickShape(StarterShape.sphere),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _ShapeCard(
                        title: 'Oval',
                        subtitle: 'Bodies & ears',
                        preview: const _OvalGraphic(),
                        onTap: () => _pickShape(StarterShape.oval),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _ShapeCard(
                        title: 'Tube',
                        subtitle: 'Arms & legs',
                        preview: const _TubeGraphic(),
                        onTap: () => _pickShape(StarterShape.tube),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _ShapeCard(
                        title: 'Cone',
                        subtitle: 'Hats & snouts',
                        preview: const _ConeGraphic(),
                        onTap: () => _pickShape(StarterShape.cone),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _ShapeCard(
                        title: 'Flat circle',
                        subtitle: 'Bases & pads',
                        preview: const _FlatCircleGraphic(),
                        onTap: () => _pickShape(StarterShape.flatCircle),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _ShapeCard(
                        title: 'Custom',
                        subtitle: 'Empty magic ring',
                        preview: const _CustomRingGraphic(),
                        onTap: () => _pickShape(StarterShape.custom),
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
    );

    if (showBack) {
      return Scaffold(body: PaperBackground(child: content));
    }
    return Scaffold(backgroundColor: Colors.transparent, body: content);
  }

  void _pickShape(StarterShape shape) {
    if (onSelectShape != null) {
      onSelectShape!(shape);
    } else {
      onChoose(NewChoice.sample);
    }
  }
}

class _CompactActionTile extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final VoidCallback onTap;

  const _CompactActionTile({
    required this.label,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Squish(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Icon(icon, color: iconColor, size: 25),
                ),
                const SizedBox(height: 8),
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: Pond.darkGreen,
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

class _ShapeCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget preview;
  final VoidCallback onTap;

  const _ShapeCard({
    required this.title,
    required this.subtitle,
    required this.preview,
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
            padding: const EdgeInsets.fromLTRB(13, 14, 12, 14),
            child: Row(
              children: [
                SizedBox(
                  width: 42,
                  height: 42,
                  child: Center(child: preview),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: Pond.darkGreen,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: Pond.darkGreen.withValues(alpha: 0.56),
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
    );
  }
}

class _SphereGraphic extends StatelessWidget {
  const _SphereGraphic();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: Alignment(-0.3, -0.35),
          radius: 0.82,
          colors: [Color(0xFFA7BC7A), Pond.moss, Color(0xFF4D6330)],
          stops: [0.0, 0.58, 1.0],
        ),
      ),
    );
  }
}

class _OvalGraphic extends StatelessWidget {
  const _OvalGraphic();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 31,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        gradient: const RadialGradient(
          center: Alignment(-0.3, -0.35),
          radius: 0.85,
          colors: [Color(0xFF3E8A9B), Pond.teal, Color(0xFF0A3945)],
          stops: [0.0, 0.58, 1.0],
        ),
      ),
    );
  }
}

class _TubeGraphic extends StatelessWidget {
  const _TubeGraphic();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 30,
      height: 38,
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(16),
          topRight: Radius.circular(16),
          bottomLeft: Radius.circular(8),
          bottomRight: Radius.circular(8),
        ),
        gradient: RadialGradient(
          center: Alignment(-0.3, -0.35),
          radius: 0.9,
          colors: [Color(0xFFE5B4AC), Pond.rose, Color(0xFFA26158)],
          stops: [0.0, 0.58, 1.0],
        ),
      ),
    );
  }
}

class _ConeGraphic extends StatelessWidget {
  const _ConeGraphic();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(34, 36),
      painter: _ConePainter(),
    );
  }
}

class _ConePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width / 2, 2)
      ..lineTo(size.width - 3, size.height - 6)
      ..quadraticBezierTo(
        size.width / 2,
        size.height + 1,
        3,
        size.height - 6,
      )
      ..close();

    final paint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment(-0.6, -0.7),
        end: Alignment(0.8, 0.9),
        colors: [Color(0xFFD7D1A4), Color(0xFFB9AF72), Color(0xFF7D7544)],
        stops: [0.0, 0.58, 1.0],
      ).createShader(Offset.zero & size);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _FlatCircleGraphic extends StatelessWidget {
  const _FlatCircleGraphic();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 19,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        gradient: const RadialGradient(
          center: Alignment(-0.2, -0.35),
          radius: 0.9,
          colors: [AppColors.mossSoft, Pond.moss, AppColors.moss],
          stops: [0.0, 0.62, 1.0],
        ),
        boxShadow: const [
          BoxShadow(
            color: AppColors.moss,
            offset: Offset(0, 3),
            blurRadius: 0,
          ),
        ],
      ),
    );
  }
}

class _CustomRingGraphic extends StatelessWidget {
  const _CustomRingGraphic();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(36, 36),
      painter: _DashedCirclePainter(),
      child: Center(
        child: Icon(
          Icons.add_rounded,
          size: 18,
          color: Pond.darkGreen.withValues(alpha: 0.55),
        ),
      ),
    );
  }
}

class _DashedCirclePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 1.5;

    final fillPaint = Paint()..color = Pond.paper;
    canvas.drawCircle(center, radius, fillPaint);

    final dashPaint = Paint()
      ..color = Pond.darkGreen.withValues(alpha: 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;

    const dashCount = 12;
    const sweep = (2 * math.pi) / dashCount;
    for (var i = 0; i < dashCount; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        i * sweep,
        sweep * 0.55,
        false,
        dashPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
