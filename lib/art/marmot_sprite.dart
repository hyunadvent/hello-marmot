import 'package:flutter/material.dart';

import '../app/palette.dart';
import 'art_assets.dart';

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
/// 그림은 `assets/images/marmot/<덩치>_<포즈>.png`(캐릭터 시트에서 오려 덩치별로 변형한 것).
/// 덩치 3종은 포즈마다 같은 캔버스라서 같은 [height]로 그리면 작은 마멋은 작고 동그랗게,
/// 큰 마멋은 넓고 빵빵하게 보인다. 너비는 `height × ArtAssets.marmotAspect(pose)`.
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
    final width = height * ArtAssets.marmotAspect(pose);
    return SizedBox(
      height: height,
      width: width,
      child: Image.asset(
        ArtAssets.marmot(size, pose),
        fit: BoxFit.contain,
        alignment: Alignment.bottomCenter,
        filterQuality: FilterQuality.medium,
        gaplessPlayback: true,
        excludeFromSemantics: true,
        errorBuilder: (context, error, stack) => _Fallback(size: size, height: height),
      ),
    );
  }
}

/// 그림을 못 읽었을 때(에셋 누락 등) 쓰는 임시 그림.
class _Fallback extends StatelessWidget {
  const _Fallback({required this.size, required this.height});

  final MarmotSize size;
  final double height;

  @override
  Widget build(BuildContext context) {
    final shrink = switch (size) {
      MarmotSize.small => 0.78,
      MarmotSize.medium => 0.9,
      MarmotSize.large => 1.0,
    };
    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        height: height * shrink,
        width: height * shrink * 0.85,
        decoration: BoxDecoration(
          color: Palette.fur,
          border: Border.all(color: Palette.outline, width: height / 30),
          borderRadius: BorderRadius.circular(height / 2),
        ),
      ),
    );
  }
}
