import 'package:flutter/material.dart';

import 'game_art.dart';

/// 바느질 선 크림 말풍선(꼬리 왼쪽 아래) + 잎 장식. 게임 화면 안내·튜토리얼이 함께 쓴다.
class SpeechBubble extends StatelessWidget {
  const SpeechBubble({super.key, required this.child, this.minHeight = 64, this.leaves = true});

  final Widget child;
  final double minHeight;
  final bool leaves;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          constraints: BoxConstraints(minHeight: minHeight),
          alignment: Alignment.center,
          padding: const EdgeInsets.fromLTRB(18, 10, 16, 22),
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
