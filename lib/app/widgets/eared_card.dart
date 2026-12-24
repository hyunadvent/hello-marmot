import 'package:flutter/material.dart';

import '../palette.dart';
import 'wood.dart';

/// 마멋 둥근 귀가 달린 큰 카드(참고 UI의 고양이 귀 카드 자리).
/// [title]은 귀 아래 왼쪽에 큰 글자로 붙는다. [child]는 그 아래 내용.
class EaredCard extends StatelessWidget {
  const EaredCard({
    super.key,
    this.title,
    this.titleIcon,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(16, 8, 16, 16),
    this.fill = Wood.cream,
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
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 16, 4),
                child: Row(
                  children: [
                    if (titleIcon != null) ...[Icon(titleIcon, color: Wood.text, size: 32), const SizedBox(width: 10)],
                    Text(title!, style: const TextStyle(color: Wood.text, fontSize: 28)),
                  ],
                ),
              ),
            Flexible(child: Padding(padding: padding, child: child)),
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
    const rim = 6.0;
    // 마멋 둥근 귀 두 개(카드 뒤): 털색 + 분홍 안쪽 + 갈색 선.
    for (final cx in [size.width * 0.17, size.width * 0.36]) {
      final ear = Rect.fromCenter(center: Offset(cx, top + 4), width: 54, height: 50);
      canvas.drawOval(ear.inflate(1), Paint()..color = Wood.outline);
      canvas.drawOval(ear.deflate(1.2), Paint()..color = const Color(0xFFE2B47C));
      canvas.drawOval(
        Rect.fromCenter(center: Offset(cx, top + 2), width: 28, height: 26),
        Paint()..color = Palette.cheek.withValues(alpha: 0.75),
      );
    }
    final outer = RRect.fromLTRBR(0, top, size.width, size.height - 4, const Radius.circular(30));
    // 아래 두께 + 바깥 선 + 나무 테 + 안쪽 크림.
    canvas.drawRRect(outer.shift(const Offset(0, 4)).inflate(1.6), Paint()..color = Wood.outline);
    canvas.drawRRect(outer.shift(const Offset(0, 4)), Paint()..color = Wood.rimShade);
    canvas.drawRRect(outer.inflate(1.6), Paint()..color = Wood.outline);
    canvas.drawRRect(outer, Paint()..color = Wood.rim);
    // 위쪽 밝은 결. 둥근 모서리 밖으로 삐져나오지 않게 카드 모양으로 자른다.
    canvas
      ..save()
      ..clipRRect(outer.deflate(1.4))
      ..drawRect(Rect.fromLTRB(0, top, size.width, top + 10), Paint()..color = Wood.rimLight)
      ..restore();
    final inner = outer.deflate(rim);
    canvas.drawRRect(inner, Paint()..color = fill);
    canvas.drawRRect(
      inner,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Wood.innerLine,
    );
  }

  @override
  bool shouldRepaint(_EaredCardPainter old) => old.fill != fill;
}
