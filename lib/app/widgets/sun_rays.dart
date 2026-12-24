import 'dart:math';

import 'package:flutter/material.dart';

/// 뒤에서 천천히 도는 햇살(축하 장면). 가운데가 밝고 바깥은 스르르 사라진다.
class SunRays extends StatefulWidget {
  const SunRays({super.key, required this.size, this.color = const Color(0xFFFFE79A), this.count = 12});
  final double size;
  final Color color;
  final int count;

  @override
  State<SunRays> createState() => _SunRaysState();
}

class _SunRaysState extends State<SunRays> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(seconds: 16))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: RotationTransition(
        turns: _c,
        child: CustomPaint(size: Size.square(widget.size), painter: _RayPainter(widget.color, widget.count)),
      ),
    ),
  );
}

class _RayPainter extends CustomPainter {
  _RayPainter(this.color, this.count);
  final Color color;
  final int count;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.width / 2;
    final paint =
        Paint()
          ..shader = RadialGradient(
            colors: [color.withValues(alpha: 0.95), color.withValues(alpha: 0.5), color.withValues(alpha: 0)],
            stops: const [0, 0.45, 1],
          ).createShader(Rect.fromCircle(center: c, radius: r));
    final path = Path();
    for (var i = 0; i < count; i++) {
      final a = 2 * pi * i / count, half = pi / count * 0.55;
      path
        ..moveTo(c.dx, c.dy)
        ..lineTo(c.dx + cos(a - half) * r, c.dy + sin(a - half) * r)
        ..lineTo(c.dx + cos(a + half) * r, c.dy + sin(a + half) * r)
        ..close();
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_RayPainter old) => old.color != color || old.count != count;
}
