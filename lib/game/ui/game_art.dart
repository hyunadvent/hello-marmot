import 'package:flutter/painting.dart';

/// 게임 화면 2차 디자인(`docs/reference/게임 화면 목표.png`) 그림 경로.
/// 그림은 `tools/art/game_v2.py`가 만든다. 9-조각 좌표는 1배 그림 기준.
class GameArt {
  GameArt._();

  static const _bg = 'assets/images/bg';
  static const _t = 'assets/images/tiles';
  static const _u = 'assets/images/ui';

  /// 화면 전체 잔디밭(한 장, BoxFit.cover).
  static const meadow = '$_bg/game_meadow.webp';

  /// 나무 쟁반 판 틀(150x150). 칸은 [boardPadding] 안쪽에 놓는다.
  static const boardFrame = '$_bg/board_frame.png';
  static const boardFrameSlice = Rect.fromLTRB(23, 23, 127, 127);
  static const boardPadding = EdgeInsets.fromLTRB(12, 12, 12, 15);

  // 육각형 판(tools/art/hex_tiles.py). 칸 그림은 너비 64 · 높이 74.
  /// 큰 육각형 나무 쟁반 한 장([size]는 가장 긴 줄의 칸 수: 5 · 6).
  static String hexBoard(int size) => '$_bg/hex_board_$size.png';

  /// 쟁반이 칸들([width]×[height])보다 큰 만큼. 단위는 칸 너비. 아래쪽 두께 때문에 칸들은 조금 위에 놓인다.
  static Size hexBoardSize(double width, double height) => Size(width + 0.6, height + 0.5013);
  static const hexBoardLift = 0.06;
  static const hexSand = '$_t/hex_sand.png';
  static const hexSandAlt = '$_t/hex_sand_alt.png';
  static const hexAwake = '$_t/hex_awake.png';
  static const hexHole = '$_t/hex_hole.png';
  static const hexGlow = '$_t/hex_glow.png';
  static const hexFog = '$_t/hex_fog.png';
  static String hexBushAt(int row, int col) => '$_t/hex_bush_${(row * 2 + col) % 3}.png';

  /// 육각형 판에서만 쓰는 칸 그림(그 판에 들어갈 때 미리 읽는다).
  static const hexAll = [
    '$_t/hex_bush_0.png',
    '$_t/hex_bush_1.png',
    '$_t/hex_bush_2.png',
    hexSand,
    hexSandAlt,
    hexAwake,
    hexHole,
    hexGlow,
    hexFog,
  ];

  static String bushAt(int row, int col) => '$_t/bush_${(row * 7 + col * 3) % 3}.png';
  static String sandAt(int row, int col) => (row + col).isOdd ? '$_t/sand_alt.png' : '$_t/sand.png';
  static const sand = '$_t/sand.png';
  static const awake = '$_t/awake_v2.png';
  static const hole = '$_t/hole_v2.png';

  /// 안개 숫자 칸 둘레의 뭉게 안개(tools/art/rule_tiles.py). 바닥 위에 얹는다.
  static const fog = '$_t/fog.png';
  static String rice(int n) => '$_t/rice_v2_$n.png';

  /// 칸보다 20% 큰 노란 빛 테(칸 가운데에 맞춰 얹는다).
  static const glowRing = '$_t/glow_ring.png';
  static const glowRingScale = 1.2;

  static const tapRipple = '$_u/tap_ripple.png';

  /// 마멋 팔·발(63x90). 손끝은 그림의 (26%, 14%) 지점.
  static const pawArm = '$_u/paw_arm.png';
  static const pawArmAspect = 63 / 90;
  static const pawTip = Offset(0.26, 0.14);

  /// 나무 리본 제목(236x44).
  static const ribbon = '$_u/ribbon.png';
  static const ribbonSlice = Rect.fromLTRB(55, 11, 181, 31);
  static const leafPair = '$_u/leaf_pair.png';
  static const leafPairFlip = '$_u/leaf_pair_flip.png';

  /// 나무 테 크림 알약(120x44).
  static const hudPill = '$_u/hud_pill.png';
  static const hudPillSlice = Rect.fromLTRB(24, 20, 96, 24);

  /// 나무 테 둥근 버튼(62x64). 아이콘은 위쪽 62x62 가운데에.
  static const roundBtn = '$_u/round_btn.png';
  static const roundBtnOn = '$_u/round_btn_on.png';
  static const roundBtnAspect = 62 / 64;
  static const iconUndo = '$_u/icon_undo.png';
  static const iconBulb = '$_u/icon_bulb.png';
  static const iconRiceMode = '$_u/icon_rice_mode.png';
  static const iconPause = '$_u/icon_pause.png';
  static const iconMarmotHead = '$_u/icon_marmot_head.png';
  static const iconStopwatch = '$_u/icon_stopwatch.png';

  /// 바느질 선 말풍선(240x84, 꼬리 왼쪽 아래).
  static const bubble = '$_u/bubble_v2.png';
  static const bubbleSlice = Rect.fromLTRB(40, 22, 200, 50);

  static const decoSprout = '$_u/deco_sprout.png';
  static const decoMushrooms = '$_u/deco_mushrooms.png';
  static const decoClover = '$_u/deco_clover.png';
  static const decoDandelion = '$_u/deco_dandelion.png';
  static const decoGrass = '$_u/deco_grass.png';

  static const all = [
    meadow,
    boardFrame,
    '$_t/bush_0.png',
    '$_t/bush_1.png',
    '$_t/bush_2.png',
    sand,
    '$_t/sand_alt.png',
    awake,
    hole,
    fog,
    '$_t/rice_v2_1.png',
    '$_t/rice_v2_2.png',
    '$_t/rice_v2_3.png',
    glowRing,
    tapRipple,
    pawArm,
    ribbon,
    leafPair,
    leafPairFlip,
    hudPill,
    roundBtn,
    roundBtnOn,
    iconUndo,
    iconBulb,
    iconRiceMode,
    iconPause,
    iconMarmotHead,
    iconStopwatch,
    bubble,
    decoSprout,
    decoMushrooms,
    decoClover,
    decoDandelion,
    decoGrass,
  ];
}
