import 'dart:math' as math;

import 'package:flutter/material.dart';

class Snowfall extends StatefulWidget {
  const Snowfall({super.key});

  @override
  State<Snowfall> createState() => _SnowfallState();
}

class _SnowfallState extends State<Snowfall>
    with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 60),
  )..repeat();

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      RepaintBoundary(child: CustomPaint(painter: _SnowPainter(_clock)));
}

class _SnowPainter extends CustomPainter {
  _SnowPainter(this.clock) : super(repaint: clock);

  final Animation<double> clock;

  static final _crystal = _buildCrystal();

  static Path _buildCrystal() {
    final path = Path();
    for (var arm = 0; arm < 6; arm++) {
      final angle = arm * math.pi / 3;
      final x = math.cos(angle);
      final y = math.sin(angle);
      path
        ..moveTo(0, 0)
        ..lineTo(7 * x, 7 * y)
        ..moveTo(5 * x - 1.6 * y, 5 * y + 1.6 * x)
        ..lineTo(3.4 * x, 3.4 * y)
        ..lineTo(5 * x + 1.6 * y, 5 * y - 1.6 * x);
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final ice = Paint()..color = const Color(0x6698BDD6);
    final snow = Paint()..color = const Color(0xDCFFFFFF);
    final crystal = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    const flakeCount = 17;
    for (var i = 0; i < flakeCount; i++) {
      // Whole trips per cycle keep the motion seamless when the clock loops.
      final progress = clock.value * (2 + i % 3) + i * 0.618;
      final center = Offset(
        size.width * ((i + 0.5) / flakeCount) +
            10 * math.sin(4 * math.pi * progress),
        (size.height + 18) * (progress % 1) - 9,
      );
      if (i % 4 == 2) {
        canvas.save();
        canvas.translate(center.dx, center.dy);
        canvas.rotate((i % 8 == 2 ? 1 : -1) * math.pi * progress);
        canvas.drawPath(
          _crystal,
          crystal
            ..color = ice.color
            ..strokeWidth = 2.3,
        );
        canvas.drawPath(
          _crystal,
          crystal
            ..color = snow.color
            ..strokeWidth = 1.2,
        );
        canvas.restore();
        continue;
      }
      final radius = 1.4 + (i * 3 % 5) * 0.4;
      canvas.drawCircle(center, radius + 0.7, ice);
      canvas.drawCircle(center, radius, snow);
    }
  }

  @override
  bool shouldRepaint(_SnowPainter oldDelegate) => clock != oldDelegate.clock;
}
