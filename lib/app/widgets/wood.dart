import 'package:flutter/material.dart';

/// 게임 화면 2차 디자인(나무 테·파스텔 잔디밭)을 로비·지도·팝업에도 쓰기 위한 공용 조각.
/// 그림은 `tools/art/game_v2.py`가 만든다(게임 화면의 `GameArt`와 같은 파일).
class Wood {
  Wood._();

  // 색(목표 그림에서 뽑은 값)
  static const outline = Color(0xFF62402A); // 나무 테 바깥 선
  static const rim = Color(0xFFCEA06E); // 나무 테
  static const rimLight = Color(0xFFE2BA88);
  static const rimShade = Color(0xFF966C46); // 아래 두께
  static const innerLine = Color(0xFFB0825A);
  static const cream = Color(0xFFFCF6E6);
  static const creamDeep = Color(0xFFF3E6CC);
  static const yellow = Color(0xFFF4CB6C);
  static const green = Color(0xFFBFD98A);
  static const text = Color(0xFF5E3E26);
  static const textSub = Color(0xFF8A6A4E);
  static const meadowColor = Color(0xFFC9D68B);

  // 그림
  static const meadow = 'assets/images/bg/game_meadow.webp';
  static const logo = 'assets/images/ui/logo.png'; // 잔디·나무 글자 로고(가로:세로 ≈ 1397:330)
  static const frame = 'assets/images/bg/board_frame.png';
  static const frameSlice = Rect.fromLTRB(23, 23, 127, 127);
  static const pill = 'assets/images/ui/hud_pill.png';
  static const pillSlice = Rect.fromLTRB(24, 20, 96, 24);
  static const ribbon = 'assets/images/ui/ribbon.png';
  static const ribbonSlice = Rect.fromLTRB(55, 11, 181, 31);
  static const roundBtn = 'assets/images/ui/round_btn.png';
  static const roundBtnAspect = 62 / 64;
  static const leafPair = 'assets/images/ui/leaf_pair.png';
  static const iconGear = 'assets/images/ui/icon_gear.png';
  static const iconBack = 'assets/images/ui/icon_back.png';
  static const iconMarmotHead = 'assets/images/ui/icon_marmot_head.png';
  static const starFull = 'assets/images/ui/star_full.png';
  static const starEmpty = 'assets/images/ui/star_empty.png';
  static const lock = 'assets/images/ui/lock.png';
  static const decoSprout = 'assets/images/ui/deco_sprout.png';
  static const decoMushrooms = 'assets/images/ui/deco_mushrooms.png';
  static const decoClover = 'assets/images/ui/deco_clover.png';
  static const decoDandelion = 'assets/images/ui/deco_dandelion.png';
  static const decoGrass = 'assets/images/ui/deco_grass.png';

  /// 글자 둘레 갈색 테(밝은 글자를 그림 위에 얹을 때).
  static const outlineShadows = [
    Shadow(color: Color(0xFF7A5030), offset: Offset(0, 1.6)),
    Shadow(color: Color(0xFF7A5030), offset: Offset(1.4, 0)),
    Shadow(color: Color(0xFF7A5030), offset: Offset(-1.4, 0)),
    Shadow(color: Color(0xFF7A5030), offset: Offset(0, -1.4)),
    Shadow(color: Color(0xFF7A5030), offset: Offset(1, 1)),
    Shadow(color: Color(0xFF7A5030), offset: Offset(-1, 1)),
  ];
}

/// 나무 테 상자: 바깥 갈색 선 + 나무 테 + 안쪽 [fill]. 아래에 [depth]만큼 두께가 보인다.
class WoodBox extends StatelessWidget {
  const WoodBox({
    super.key,
    required this.child,
    this.fill = Wood.cream,
    this.radius = 22,
    this.rimWidth = 5,
    this.depth = 4,
    this.padding = EdgeInsets.zero,
    this.width,
    this.height,
  });

  final Widget child;
  final Color fill;
  final double radius;
  final double rimWidth;
  final double depth;
  final EdgeInsets padding;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final inner = (radius - rimWidth).clamp(2.0, radius);
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Wood.rim,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: Wood.outline, width: 2),
        boxShadow: [
          if (depth > 0) BoxShadow(color: Wood.rimShade, offset: Offset(0, depth)),
          if (depth > 0) BoxShadow(color: Wood.outline, offset: Offset(0, depth + 1.6)),
        ],
      ),
      padding: EdgeInsets.all(rimWidth - 2),
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          color: fill,
          borderRadius: BorderRadius.circular(inner),
          border: Border.all(color: Wood.innerLine, width: 1.2),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(fill, Colors.white, 0.35)!, fill, fill],
            stops: const [0, 0.35, 1],
          ),
        ),
        child: child,
      ),
    );
  }
}

/// 나무 리본 제목(오른쪽 위 잎 장식).
class WoodRibbon extends StatelessWidget {
  const WoodRibbon({super.key, required this.title, this.fontSize = 19, this.minWidth = 236});

  final String title;
  final double fontSize;
  final double minWidth;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          height: 44,
          constraints: BoxConstraints(minWidth: minWidth, maxWidth: 330),
          padding: const EdgeInsets.fromLTRB(54, 7, 54, 13),
          decoration: const BoxDecoration(
            image: DecorationImage(image: AssetImage(Wood.ribbon), centerSlice: Wood.ribbonSlice),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              title,
              maxLines: 1,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Jua',
                fontSize: fontSize,
                height: 1.1,
                color: const Color(0xFFFFF8EA),
                shadows: Wood.outlineShadows,
              ),
            ),
          ),
        ),
        Positioned(right: 30, top: -9, child: IgnorePointer(child: Image.asset(Wood.leafPair, height: 22))),
      ],
    );
  }
}

/// 알약 안의 수. 글꼴의 숫자가 줄 가운데보다 조금 위에 놓여, 옆 그림과 가운데가 맞게 살짝 내린다.
class PillText extends StatelessWidget {
  const PillText(this.child, {super.key});
  final Text child;

  @override
  Widget build(BuildContext context) => Transform.translate(offset: const Offset(0, 1.5), child: child);
}

/// 화면 머리: 왼쪽 버튼 · 나무 리본 제목 · 오른쪽 알약. 좁은 화면에서는 리본이 양쪽에 걸치지 않게 그 사이에 맞춘다.
class RibbonHeader extends StatelessWidget {
  const RibbonHeader({super.key, required this.title, required this.leading, required this.trailing});
  final String title;
  final Widget leading;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    final ribbon = WoodRibbon(title: title, fontSize: 21, minWidth: 176);
    return LayoutBuilder(
      builder:
          (context, box) =>
              box.maxWidth < 350
                  ? Row(
                    children: [
                      leading,
                      const SizedBox(width: 6),
                      Expanded(child: FittedBox(fit: BoxFit.scaleDown, child: ribbon)),
                      const SizedBox(width: 6),
                      trailing,
                    ],
                  )
                  : Stack(
                    alignment: Alignment.center,
                    children: [
                      ribbon,
                      Align(alignment: Alignment.centerRight, child: trailing),
                      Align(alignment: Alignment.centerLeft, child: leading),
                    ],
                  ),
    );
  }
}

/// 나무 테 크림 알약(높이 44). 상단 정보 칸에 쓴다.
class WoodPill extends StatelessWidget {
  const WoodPill({super.key, required this.child, this.padding = const EdgeInsets.fromLTRB(12, 4, 12, 7)});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      padding: padding,
      decoration: const BoxDecoration(
        image: DecorationImage(image: AssetImage(Wood.pill), centerSlice: Wood.pillSlice),
      ),
      child: Center(widthFactor: 1, child: child),
    );
  }
}

/// 파스텔 잔디밭 한 장 바탕(게임 화면과 같은 그림).
class MeadowBackdrop extends StatelessWidget {
  const MeadowBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Wood.meadowColor,
        image: DecorationImage(image: AssetImage(Wood.meadow), fit: BoxFit.cover),
      ),
      child: SizedBox.expand(child: child),
    );
  }
}
