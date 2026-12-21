import 'package:flutter/material.dart';

import '../palette.dart';

/// 크림 바탕 + 격자무늬 + (선택) 아래쪽 잔디.
class GridBackdrop extends StatelessWidget {
  const GridBackdrop({super.key, this.child, this.grassHeight = 0});

  final Widget? child;

  /// 0보다 크면 화면 아래에 잔디띠를 깐다.
  final double grassHeight;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _GridPainter(grassHeight),
      child: SizedBox.expand(child: child),
    );
  }
}

class _GridPainter extends CustomPainter {
  _GridPainter(this.grassHeight);
  final double grassHeight;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Palette.cream);
    final line = Paint()
      ..color = Palette.gridLine
      ..strokeWidth = 2;
    const step = 36.0;
    for (var x = 0.0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), line);
    }
    for (var y = 0.0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
    if (grassHeight > 0) {
      final top = size.height - grassHeight;
      final path = Path()..moveTo(0, top);
      const bump = 40.0;
      for (var x = 0.0; x < size.width; x += bump) {
        path.quadraticBezierTo(x + bump / 2, top - 14, x + bump, top);
      }
      path
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close();
      canvas.drawPath(path, Paint()..color = Palette.grass);
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5
          ..color = Palette.outline,
      );
    }
  }

  @override
  bool shouldRepaint(_GridPainter old) => old.grassHeight != grassHeight;
}

/// 별 0~3개 줄. [filled]만큼 노랗게 채운다.
class StarRow extends StatelessWidget {
  const StarRow({super.key, required this.filled, this.total = 3, this.size = 20});

  final int filled;
  final int total;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < total; i++)
          Icon(
            Icons.star_rounded,
            size: size,
            color: i < filled ? Palette.riceCracker : Palette.gridLine,
            shadows: const [Shadow(color: Palette.outline, blurRadius: 0, offset: Offset(0, 1))],
          ),
      ],
    );
  }
}
