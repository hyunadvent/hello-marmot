import 'package:flutter/material.dart';

import '../palette.dart';

/// 마멋 둥근 귀가 달린 큰 카드(참고 UI의 고양이 귀 카드 자리).
/// [title]은 귀 아래 왼쪽에 큰 글자로 붙는다. [child]는 그 아래 내용.
class EaredCard extends StatelessWidget {
  const EaredCard({
    super.key,
    this.title,
    this.titleIcon,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(16, 8, 16, 16),
    this.fill = Palette.cream,
  });

  final String? title;
  final IconData? titleIcon;
  final Widget child;
  final EdgeInsets padding;
  final Color fill;

  static const double earHeight = 26;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _EaredCardPainter(fill),
      child: Padding(
        padding: EdgeInsets.only(top: earHeight + 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 16, 4),
                child: Row(
                  children: [
                    if (titleIcon != null) ...[
                      Icon(titleIcon, color: Palette.outline, size: 34),
                      const SizedBox(width: 10),
                    ],
                    Text(
                      title!,
                      style: const TextStyle(
                        color: Palette.outline,
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: Padding(padding: padding, child: child),
            ),
          ],
        ),
      ),
    );
  }
}

class _EaredCardPainter extends CustomPainter {
  _EaredCardPainter(this.fill);
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    const top = EaredCard.earHeight;
    final body = Path()
      ..addRRect(RRect.fromLTRBR(0, top, size.width, size.height, const Radius.circular(30)));
    // 귀: 둥근 삼각형 모양을 원 두 개로 근사해 몸통과 합친다.
    Path ear(double cx) => Path()
      ..addOval(Rect.fromCenter(center: Offset(cx, top + 6), width: 64, height: 56));
    var shape = Path.combine(PathOperation.union, body, ear(size.width * 0.17));
    shape = Path.combine(PathOperation.union, shape, ear(size.width * 0.50));
    canvas.drawPath(shape, Paint()..color = fill);
    canvas.drawPath(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeJoin = StrokeJoin.round
        ..color = Palette.outline,
    );
    // 귀 안쪽 분홍.
    for (final cx in [size.width * 0.17, size.width * 0.50]) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(cx, top + 2), width: 30, height: 30),
        Paint()..color = Palette.cheek.withValues(alpha: 0.55),
      );
    }
  }

  @override
  bool shouldRepaint(_EaredCardPainter old) => old.fill != fill;
}
