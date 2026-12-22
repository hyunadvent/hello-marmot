import 'dart:math';

import 'package:flutter/material.dart';

/// 판을 깼을 때 위에서 흩날리는 색종이와 잎. 한 번 쏟아지고 끝난다.
class Confetti extends StatefulWidget {
  const Confetti({super.key, this.count = 70, this.duration = const Duration(milliseconds: 3400)});

  final int count;
  final Duration duration;

  @override
  State<Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<Confetti> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: widget.duration)..forward();
  late final List<_Piece> _pieces = _make();

  List<_Piece> _make() {
    final r = Random();
    return [
      for (var i = 0; i < widget.count; i++)
        _Piece(
          x: r.nextDouble(),
          delay: r.nextDouble() * 0.35,
          speed: 0.75 + r.nextDouble() * 0.5,
          sway: 8 + r.nextDouble() * 22,
          phase: r.nextDouble() * 2 * pi,
          spin: (r.nextDouble() - 0.5) * 14,
          size: 6 + r.nextDouble() * 6,
          color: _colors[r.nextInt(_colors.length)],
          shape: r.nextInt(3),
        ),
    ];
  }

  static const _colors = [
    Color(0xFFF4CB6C), // 쌀과자 노랑
    Color(0xFFE9806E), // 하트 분홍
    Color(0xFF9CC45E), // 잔디
    Color(0xFFFFF4DC), // 크림
    Color(0xFF8CC7D6), // 하늘
    Color(0xFFF2A3A0), // 볼 분홍
  ];

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(child: CustomPaint(painter: _ConfettiPainter(_c, _pieces), size: Size.infinite)),
  );
}

class _Piece {
  const _Piece({
    required this.x,
    required this.delay,
    required this.speed,
    required this.sway,
    required this.phase,
    required this.spin,
    required this.size,
    required this.color,
    required this.shape,
  });
  final double x, delay, speed, sway, phase, spin, size;
  final Color color;

  /// 0 종이 조각, 1 동그라미, 2 잎.
  final int shape;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.anim, this.pieces) : super(repaint: anim);
  final Animation<double> anim;
  final List<_Piece> pieces;

  @override
  void paint(Canvas canvas, Size size) {
    if (anim.isCompleted) return;
    final t = anim.value;
    for (final p in pieces) {
      final local = (t - p.delay) / (1 - p.delay);
      if (local <= 0) continue;
      final y = -20 + local * p.speed * (size.height + 60);
      if (y > size.height + 20) continue;
      final x = p.x * size.width + sin(p.phase + local * 7) * p.sway;
      final fade = ((1 - local) / 0.25).clamp(0.0, 1.0);
      final paint = Paint()..color = p.color.withValues(alpha: fade);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.phase + local * p.spin);
      // 종이가 앞뒤로 팔랑이는 느낌.
      canvas.scale(1, 0.35 + 0.65 * cos(p.phase + local * 12).abs());
      switch (p.shape) {
        case 0:
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * 1.5),
              const Radius.circular(1.5),
            ),
            paint,
          );
        case 1:
          canvas.drawCircle(Offset.zero, p.size * 0.5, paint);
        default:
          final h = p.size;
          canvas.drawPath(
            Path()
              ..moveTo(0, -h)
              ..quadraticBezierTo(h * 0.8, 0, 0, h)
              ..quadraticBezierTo(-h * 0.8, 0, 0, -h),
            paint,
          );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => false;
}
