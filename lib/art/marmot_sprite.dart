import 'package:flutter/material.dart';

import '../app/palette.dart';

/// 마멋 덩치. 무게 = 정답 쌀과자 수.
enum MarmotSize {
  small(1),
  medium(2),
  large(3);

  const MarmotSize(this.weight);
  final int weight;

  static MarmotSize fromWeight(int w) => values.firstWhere((s) => s.weight == w);
}

/// 마멋 포즈. 캐릭터 시트의 6가지 포즈 + 게임에 필요한 추가 포즈.
enum MarmotPose {
  idle, // 기본 포즈
  wave, // 대표 캐릭터(손 흔들며 "아야~")
  alarmed, // 발견됐다! (칸을 열었을 때, 깜짝 타이머)
  hiding, // 숨어있기
  victory, // 승리 / 만세
  sleeping, // 잠자기 (진정 성공)
  eating, // 쌀과자 먹는 중 (정답 처리)
  fleeing, // 도망 (판정 실패)
}

/// 화면 어디서든 마멋을 그릴 때 쓰는 단 하나의 위젯.
///
/// 계약(바뀌면 안 됨): 생성자 인자 `size`, `pose`, `height`.
/// 내부 구현(어떤 이미지 파일을 쓰는지)은 아트 세션이 바꾼다.
/// 지금은 이미지가 없을 때 쓰는 임시 그림이다.
class MarmotSprite extends StatelessWidget {
  const MarmotSprite({
    super.key,
    this.size = MarmotSize.medium,
    this.pose = MarmotPose.idle,
    this.height = 120,
  });

  final MarmotSize size;
  final MarmotPose pose;
  final double height;

  @override
  Widget build(BuildContext context) {
    final widthFactor = switch (size) {
      MarmotSize.small => 0.95,
      MarmotSize.medium => 0.8,
      MarmotSize.large => 1.05,
    };
    return SizedBox(
      height: height,
      width: height * widthFactor,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Palette.fur,
          border: Border.all(color: Palette.outline, width: height / 30),
          borderRadius: BorderRadius.circular(height / 2),
        ),
        child: Center(
          child: Text(
            '${pose.name}\n${size.weight}',
            textAlign: TextAlign.center,
            style: TextStyle(color: Palette.outline, fontSize: height / 8),
          ),
        ),
      ),
    );
  }
}
