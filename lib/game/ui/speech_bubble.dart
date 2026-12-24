import 'package:flutter/material.dart';

import 'game_art.dart';

/// 바느질 선 크림 말풍선(꼬리 왼쪽 아래) + 잎 장식. 게임 화면 안내·튜토리얼이 함께 쓴다.
class SpeechBubble extends StatelessWidget {
  const SpeechBubble({
    super.key,
    required this.child,
    this.minHeight = 64,
    this.leaves = true,
    this.padding = const EdgeInsets.fromLTRB(18, 10, 16, 22),
  });

  final Widget child;
  final double minHeight;
  final bool leaves;

  /// 안쪽 바느질 선에 글과 버튼이 닿지 않게 두는 여백(아래에는 꼬리 높이가 들어 있다).
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          constraints: BoxConstraints(minHeight: minHeight),
          alignment: Alignment.center,
          padding: padding,
          decoration: const BoxDecoration(
            image: DecorationImage(image: AssetImage(GameArt.bubble), centerSlice: GameArt.bubbleSlice),
          ),
          child: child,
        ),
        if (leaves) ...[
          Positioned(left: 14, top: -12, child: IgnorePointer(child: Image.asset(GameArt.leafPair, height: 22))),
          Positioned(right: 6, bottom: 12, child: IgnorePointer(child: Image.asset(GameArt.leafPairFlip, height: 16))),
        ],
      ],
    );
  }
}

/// 한글 말풍선이 낱말 가운데서 줄바꿈되지 않도록 낱말 안 글자 사이에 단어 결합 문자(U+2060)를 넣는다.
/// 줄은 띄어쓰기 자리에서만 바뀐다.
String keepWords(String text) {
  final b = StringBuffer();
  final runes = text.runes.toList();
  for (var i = 0; i < runes.length; i++) {
    final c = runes[i];
    b.writeCharCode(c);
    if (i + 1 < runes.length) {
      final n = runes[i + 1];
      if (!_isBreak(c) && !_isBreak(n)) b.write('\u2060');
    }
  }
  return b.toString();
}

bool _isBreak(int c) => c == 0x20 || c == 0x0A;
