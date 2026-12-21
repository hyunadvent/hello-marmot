import 'package:flutter/material.dart';

import '../palette.dart';

/// 갈색 외곽선이 둘린 큰 글자(로고·"출발!" 등).
class OutlinedText extends StatelessWidget {
  const OutlinedText(
    this.text, {
    super.key,
    this.fontSize = 32,
    this.fill = Palette.cream,
    this.stroke = Palette.outline,
    this.strokeWidth,
    this.textAlign,
  });

  final String text;
  final double fontSize;
  final Color fill;
  final Color stroke;
  final double? strokeWidth;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final w = strokeWidth ?? fontSize / 5;
    return Stack(
      alignment: Alignment.center,
      children: [
        Text(
          text,
          textAlign: textAlign,
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w900,
            foreground:
                Paint()
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = w
                  ..strokeJoin = StrokeJoin.round
                  ..color = stroke,
          ),
        ),
        Text(
          text,
          textAlign: textAlign,
          style: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w900, color: fill),
        ),
      ],
    );
  }
}
