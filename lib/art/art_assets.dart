// 이 파일은 tools/art/gen_dart.py 가 만든다. 손으로 고치지 말고 스크립트를 다시 돌린다.
import 'package:flutter/painting.dart';

import 'marmot_sprite.dart';

/// 칸 얼굴(흙구멍에서 상반신을 내민 마멋) 표정.
enum PeekMood {
  calm, // 기본(진정·발견 전 미리보기)
  alarmed, // 아야! 깜짝 타이머
  happy, // 만세(정답·승리)
  eating, // 쌀과자 먹는 중
}

/// 그림 에셋 경로. 모든 화면은 이 상수만 쓴다.
///
/// 해상도: 각 폴더의 1x 파일 + `2.0x/`·`3.0x/` 변형이 있어 `Image.asset`이 기기 배율에 맞춰 고른다.
/// 9-조각 그림은 `centerSlice:`에 `...Slice`(1x 논리 좌표)를 넘긴다.
class ArtAssets {
  ArtAssets._();

  // ---------------------------------------------------------------- 마멋

  /// 마멋 전신. 덩치 3종은 포즈마다 같은 캔버스·같은 축척이라 같은 높이로 그리면
  /// 작은 마멋은 작고 동그랗게, 큰 마멋은 넓고 빵빵하게 보인다(바닥 가운데 정렬).
  static String marmot(MarmotSize size, MarmotPose pose) =>
      'assets/images/marmot/${size.name}_${pose.name}.png';

  /// 포즈별 그림 비율(너비/높이). 덩치와 상관없이 같다.
  static double marmotAspect(MarmotPose pose) => switch (pose) {
    MarmotPose.idle => 1.1500,
    MarmotPose.wave => 1.2063,
    MarmotPose.alarmed => 1.2250,
    MarmotPose.hiding => 1.7937,
    MarmotPose.victory => 1.2500,
    MarmotPose.sleeping => 1.3438,
    MarmotPose.eating => 1.1500,
    MarmotPose.fleeing => 1.2250,
  };

  /// 칸 안에 넣는 얼굴(흙구멍에서 내민 상반신, 정사각 1x 64). 칸 크기 그대로 겹쳐 그린다.
  static String peek(MarmotSize size, PeekMood mood) =>
      'assets/images/marmot/peek_${size.name}_${mood.name}.png';

  /// 쌀과자를 받고 나온 마멋(정사각 1x 64, 잔디 없이 마멋만). 쥔 쌀과자 수 = 무게.
  static String fed(MarmotSize size) => 'assets/images/marmot/fed_${size.name}.png';

  /// 먹은 마멋 움직임 프레임(정사각 1x 64, [fed]와 같은 칸 위치·배 숫자). [fedFrames] 이름 하나.
  static String fedFrame(MarmotSize size, String frame) => 'assets/images/marmot/fed_${size.name}_$frame.png';
  static const fedFrames = ['cheer0', 'cheer1', 'place', 'idle0', 'idle1', 'blink', 'm_reach', 'm_lift', 'm_bite', 'm_chew0', 'm_chew1', 'm_crumb', 'm_yum', 'l_tall', 'l_shade', 'l_left', 'l_left2', 'l_right', 'l_right2', 'r_crouch', 'r_sit', 'r_flop', 'r_lie0', 'r_lie1', 'r_rollL', 'r_rollR', 'r_kick', 'r_side0', 'r_side1'];

  /// 로딩 화면 걷기 프레임(옆모습, 오른쪽을 봄). 0~3을 0.15초 간격으로 돌린다.
  static String walk(MarmotSize size, int frame) =>
      'assets/images/marmot/walk_${size.name}_${frame % walkFrames}.png';
  static const walkFrames = 4;
  static const walkAspect = 1.3188;

  // ---------------------------------------------------------------- 칸 (64×64 정사각)

  /// 닫힌 칸(잔디 덩어리) 3가지 무늬. 같은 판에서 섞어 쓴다.
  static const tileClosed = [
    'assets/images/tiles/closed_0.png',
    'assets/images/tiles/closed_1.png',
    'assets/images/tiles/closed_2.png',
  ];

  /// 칸 위치로 닫힌 칸 무늬 고르기(판을 다시 그려도 같은 무늬).
  static String tileClosedAt(int row, int col) =>
      tileClosed[(row * 7 + col * 13 + row * col) % tileClosed.length];

  /// 열린 칸(흙바닥) — 숫자를 위에 쓴다 (1x 64×64)
  static const tileOpen = 'assets/images/tiles/open.png';
  /// 열린 칸(조금 밝은 흙, 체크무늬용) (1x 64×64)
  static const tileOpenAlt = 'assets/images/tiles/open_alt.png';
  /// 시작 칸 반짝이(닫힌 칸 위에 겹침, 깜빡이게) (1x 64×64)
  static const tileStartSparkle = 'assets/images/tiles/start_sparkle.png';
  /// 깨어난 칸(흙바닥 + 젖혀 세운 잔디 뚜껑). 위에 peek(size, PeekMood.alarmed) (1x 64×64)
  static const tileAwake = 'assets/images/tiles/awake.png';
  /// 도망간 빈 구멍 (1x 64×64)
  static const tileHole = 'assets/images/tiles/hole.png';

  /// 칸 위 쌀과자 1·2·3개.
  static String rice(int count) => 'assets/images/tiles/rice_${count.clamp(1, 3)}.png';

  // ---------------------------------------------------------------- UI

  /// 하트(찬) (1x 48×48)
  static const heartFull = 'assets/images/ui/heart_full.png';
  /// 하트(빈) (1x 48×48)
  static const heartEmpty = 'assets/images/ui/heart_empty.png';
  /// 쌀과자 주머니(남은 무게 옆) (1x 48×48)
  static const riceBag = 'assets/images/ui/rice_bag.png';
  /// 시계 (1x 48×48)
  static const clock = 'assets/images/ui/clock.png';
  /// 타이머 배지 바탕. 글자는 badgeTimerTextRect 안에 (1x 100×40)
  static const badgeTimer = 'assets/images/ui/badge_timer.png';
  /// 일시정지(둥근 버튼) (1x 48×48)
  static const pause = 'assets/images/ui/pause.png';
  /// 실행 취소(둥근 버튼) (1x 48×48)
  static const undo = 'assets/images/ui/undo.png';
  /// 힌트(둥근 버튼) (1x 48×48)
  static const hint = 'assets/images/ui/hint.png';
  /// 쌀과자 모드 꺼짐(둥근 버튼) (1x 48×48)
  static const crackerMode = 'assets/images/ui/cracker_mode.png';
  /// 쌀과자 모드 켜짐(녹색 바탕) (1x 48×48)
  static const crackerModeOn = 'assets/images/ui/cracker_mode_on.png';
  /// 설정(둥근 버튼) (1x 48×48)
  static const settings = 'assets/images/ui/settings.png';
  /// 자물쇠 (1x 48×48)
  static const lock = 'assets/images/ui/lock.png';
  /// 별(찬) (1x 48×48)
  static const starFull = 'assets/images/ui/star_full.png';
  /// 별(빈) (1x 48×48)
  static const starEmpty = 'assets/images/ui/star_empty.png';
  /// 네잎클로버 장식 (1x 48×48)
  static const clover = 'assets/images/ui/clover.png';
  /// 반짝 별(효과) (1x 48×48)
  static const sparkle = 'assets/images/ui/sparkle.png';
  /// 튜토리얼 손가락 안내(왼쪽 위 손끝이 가리킴) (1x 48×48)
  static const pawPointer = 'assets/images/ui/paw_pointer.png';
  /// 카드 머리 장식(마멋 귀). 카드 위 왼편에 아랫변을 맞춰 얹는다 (1x 120×50)
  static const cardEars = 'assets/images/ui/card_ears.png';
  /// '헬로우 마멋' 로고 (1x 466×110)
  static const logo = 'assets/images/ui/logo.png';
  /// 징검다리 돌(열림). 숫자는 윗면 가운데(세로 46%) (1x 70×50)
  static const stoneOpen = 'assets/images/ui/stone_open.png';
  /// 징검다리 돌(잠김) (1x 70×50)
  static const stoneLocked = 'assets/images/ui/stone_locked.png';
  /// 징검다리 돌(깸, 잔디·클로버) (1x 70×50)
  static const stoneCleared = 'assets/images/ui/stone_cleared.png';

  /// 타이머 배지에서 글자를 쓸 자리(1x 논리 좌표, 배지 100×40 기준).
  static const badgeTimerTextRect = Rect.fromLTRB(40, 4, 94, 34);

  /// 주 버튼(출발!) 9-조각 (1x 120×50)
  static const btnYellow = 'assets/images/ui/btn_yellow.png';
  static const btnYellowSlice = Rect.fromLTRB(30, 20, 90, 28);
  /// 녹색 버튼 9-조각(탭 선택) (1x 120×50)
  static const btnGreen = 'assets/images/ui/btn_green.png';
  static const btnGreenSlice = Rect.fromLTRB(30, 20, 90, 28);
  /// 크림 버튼 9-조각(보조·탭 꺼짐) (1x 120×50)
  static const btnCream = 'assets/images/ui/btn_cream.png';
  static const btnCreamSlice = Rect.fromLTRB(30, 20, 90, 28);
  /// 말풍선 9-조각(꼬리 아래 왼쪽) (1x 100×60)
  static const bubble = 'assets/images/ui/bubble.png';
  static const bubbleSlice = Rect.fromLTRB(34, 16, 86, 40);
  /// 크림 카드 9-조각 (1x 80×80)
  static const panel = 'assets/images/ui/panel.png';
  static const panelSlice = Rect.fromLTRB(20, 20, 60, 60);
  /// 판 받침(잔디 윗면 + 흙 옆면) 9-조각 (1x 100×100)
  static const boardSlab = 'assets/images/bg/board_slab.png';
  static const boardSlabSlice = Rect.fromLTRB(20, 20, 80, 80);
  /// 로딩 막대 길(잔디 띠) 9-조각 (1x 100×20)
  static const loadingTrack = 'assets/images/ui/loading_track.png';
  static const loadingTrackSlice = Rect.fromLTRB(10, 5, 90, 14);

  // ---------------------------------------------------------------- 바탕

  /// 판 둘레 잔디밭(이어 붙이는 무늬, ImageRepeat.repeat) (1x 130×130)
  static const meadowTile = 'assets/images/bg/meadow_tile.png';
  /// 스테이지 지도 풀밭(꽃·클로버, 이어 붙이는 무늬) (1x 130×130)
  static const mapTile = 'assets/images/bg/map_tile.png';
  /// 시트 바탕 크림 격자(이어 붙이는 무늬) (1x 48×48)
  static const creamGridTile = 'assets/images/bg/cream_grid_tile.png';

  /// 로딩 화면에서 미리 읽을 그림 전부.
  static const all = <String>[
    'assets/images/marmot/small_idle.png',
    'assets/images/marmot/small_wave.png',
    'assets/images/marmot/small_alarmed.png',
    'assets/images/marmot/small_hiding.png',
    'assets/images/marmot/small_victory.png',
    'assets/images/marmot/small_sleeping.png',
    'assets/images/marmot/small_eating.png',
    'assets/images/marmot/small_fleeing.png',
    'assets/images/marmot/medium_idle.png',
    'assets/images/marmot/medium_wave.png',
    'assets/images/marmot/medium_alarmed.png',
    'assets/images/marmot/medium_hiding.png',
    'assets/images/marmot/medium_victory.png',
    'assets/images/marmot/medium_sleeping.png',
    'assets/images/marmot/medium_eating.png',
    'assets/images/marmot/medium_fleeing.png',
    'assets/images/marmot/large_idle.png',
    'assets/images/marmot/large_wave.png',
    'assets/images/marmot/large_alarmed.png',
    'assets/images/marmot/large_hiding.png',
    'assets/images/marmot/large_victory.png',
    'assets/images/marmot/large_sleeping.png',
    'assets/images/marmot/large_eating.png',
    'assets/images/marmot/large_fleeing.png',
    'assets/images/marmot/peek_small_calm.png',
    'assets/images/marmot/peek_small_alarmed.png',
    'assets/images/marmot/peek_small_happy.png',
    'assets/images/marmot/peek_small_eating.png',
    'assets/images/marmot/peek_medium_calm.png',
    'assets/images/marmot/peek_medium_alarmed.png',
    'assets/images/marmot/peek_medium_happy.png',
    'assets/images/marmot/peek_medium_eating.png',
    'assets/images/marmot/peek_large_calm.png',
    'assets/images/marmot/peek_large_alarmed.png',
    'assets/images/marmot/peek_large_happy.png',
    'assets/images/marmot/peek_large_eating.png',
    'assets/images/marmot/walk_small_0.png',
    'assets/images/marmot/walk_small_1.png',
    'assets/images/marmot/walk_small_2.png',
    'assets/images/marmot/walk_small_3.png',
    'assets/images/marmot/walk_medium_0.png',
    'assets/images/marmot/walk_medium_1.png',
    'assets/images/marmot/walk_medium_2.png',
    'assets/images/marmot/walk_medium_3.png',
    'assets/images/marmot/walk_large_0.png',
    'assets/images/marmot/walk_large_1.png',
    'assets/images/marmot/walk_large_2.png',
    'assets/images/marmot/walk_large_3.png',
    'assets/images/marmot/fed_small.png',
    'assets/images/marmot/fed_medium.png',
    'assets/images/marmot/fed_large.png',
    'assets/images/marmot/fed_small_cheer0.png',
    'assets/images/marmot/fed_small_cheer1.png',
    'assets/images/marmot/fed_small_place.png',
    'assets/images/marmot/fed_small_idle0.png',
    'assets/images/marmot/fed_small_idle1.png',
    'assets/images/marmot/fed_small_blink.png',
    'assets/images/marmot/fed_small_m_reach.png',
    'assets/images/marmot/fed_small_m_lift.png',
    'assets/images/marmot/fed_small_m_bite.png',
    'assets/images/marmot/fed_small_m_chew0.png',
    'assets/images/marmot/fed_small_m_chew1.png',
    'assets/images/marmot/fed_small_m_crumb.png',
    'assets/images/marmot/fed_small_m_yum.png',
    'assets/images/marmot/fed_small_l_tall.png',
    'assets/images/marmot/fed_small_l_shade.png',
    'assets/images/marmot/fed_small_l_left.png',
    'assets/images/marmot/fed_small_l_left2.png',
    'assets/images/marmot/fed_small_l_right.png',
    'assets/images/marmot/fed_small_l_right2.png',
    'assets/images/marmot/fed_small_r_crouch.png',
    'assets/images/marmot/fed_small_r_sit.png',
    'assets/images/marmot/fed_small_r_flop.png',
    'assets/images/marmot/fed_small_r_lie0.png',
    'assets/images/marmot/fed_small_r_lie1.png',
    'assets/images/marmot/fed_small_r_rollL.png',
    'assets/images/marmot/fed_small_r_rollR.png',
    'assets/images/marmot/fed_small_r_kick.png',
    'assets/images/marmot/fed_small_r_side0.png',
    'assets/images/marmot/fed_small_r_side1.png',
    'assets/images/marmot/fed_medium_cheer0.png',
    'assets/images/marmot/fed_medium_cheer1.png',
    'assets/images/marmot/fed_medium_place.png',
    'assets/images/marmot/fed_medium_idle0.png',
    'assets/images/marmot/fed_medium_idle1.png',
    'assets/images/marmot/fed_medium_blink.png',
    'assets/images/marmot/fed_medium_m_reach.png',
    'assets/images/marmot/fed_medium_m_lift.png',
    'assets/images/marmot/fed_medium_m_bite.png',
    'assets/images/marmot/fed_medium_m_chew0.png',
    'assets/images/marmot/fed_medium_m_chew1.png',
    'assets/images/marmot/fed_medium_m_crumb.png',
    'assets/images/marmot/fed_medium_m_yum.png',
    'assets/images/marmot/fed_medium_l_tall.png',
    'assets/images/marmot/fed_medium_l_shade.png',
    'assets/images/marmot/fed_medium_l_left.png',
    'assets/images/marmot/fed_medium_l_left2.png',
    'assets/images/marmot/fed_medium_l_right.png',
    'assets/images/marmot/fed_medium_l_right2.png',
    'assets/images/marmot/fed_medium_r_crouch.png',
    'assets/images/marmot/fed_medium_r_sit.png',
    'assets/images/marmot/fed_medium_r_flop.png',
    'assets/images/marmot/fed_medium_r_lie0.png',
    'assets/images/marmot/fed_medium_r_lie1.png',
    'assets/images/marmot/fed_medium_r_rollL.png',
    'assets/images/marmot/fed_medium_r_rollR.png',
    'assets/images/marmot/fed_medium_r_kick.png',
    'assets/images/marmot/fed_medium_r_side0.png',
    'assets/images/marmot/fed_medium_r_side1.png',
    'assets/images/marmot/fed_large_cheer0.png',
    'assets/images/marmot/fed_large_cheer1.png',
    'assets/images/marmot/fed_large_place.png',
    'assets/images/marmot/fed_large_idle0.png',
    'assets/images/marmot/fed_large_idle1.png',
    'assets/images/marmot/fed_large_blink.png',
    'assets/images/marmot/fed_large_m_reach.png',
    'assets/images/marmot/fed_large_m_lift.png',
    'assets/images/marmot/fed_large_m_bite.png',
    'assets/images/marmot/fed_large_m_chew0.png',
    'assets/images/marmot/fed_large_m_chew1.png',
    'assets/images/marmot/fed_large_m_crumb.png',
    'assets/images/marmot/fed_large_m_yum.png',
    'assets/images/marmot/fed_large_l_tall.png',
    'assets/images/marmot/fed_large_l_shade.png',
    'assets/images/marmot/fed_large_l_left.png',
    'assets/images/marmot/fed_large_l_left2.png',
    'assets/images/marmot/fed_large_l_right.png',
    'assets/images/marmot/fed_large_l_right2.png',
    'assets/images/marmot/fed_large_r_crouch.png',
    'assets/images/marmot/fed_large_r_sit.png',
    'assets/images/marmot/fed_large_r_flop.png',
    'assets/images/marmot/fed_large_r_lie0.png',
    'assets/images/marmot/fed_large_r_lie1.png',
    'assets/images/marmot/fed_large_r_rollL.png',
    'assets/images/marmot/fed_large_r_rollR.png',
    'assets/images/marmot/fed_large_r_kick.png',
    'assets/images/marmot/fed_large_r_side0.png',
    'assets/images/marmot/fed_large_r_side1.png',
    'assets/images/tiles/closed_0.png',
    'assets/images/tiles/closed_1.png',
    'assets/images/tiles/closed_2.png',
    'assets/images/tiles/rice_1.png',
    'assets/images/tiles/rice_2.png',
    'assets/images/tiles/rice_3.png',
    'assets/images/tiles/open.png',
    'assets/images/tiles/open_alt.png',
    'assets/images/tiles/start_sparkle.png',
    'assets/images/tiles/awake.png',
    'assets/images/tiles/hole.png',
    'assets/images/ui/heart_full.png',
    'assets/images/ui/heart_empty.png',
    'assets/images/ui/rice_bag.png',
    'assets/images/ui/clock.png',
    'assets/images/ui/badge_timer.png',
    'assets/images/ui/pause.png',
    'assets/images/ui/undo.png',
    'assets/images/ui/hint.png',
    'assets/images/ui/cracker_mode.png',
    'assets/images/ui/cracker_mode_on.png',
    'assets/images/ui/settings.png',
    'assets/images/ui/lock.png',
    'assets/images/ui/star_full.png',
    'assets/images/ui/star_empty.png',
    'assets/images/ui/clover.png',
    'assets/images/ui/sparkle.png',
    'assets/images/ui/paw_pointer.png',
    'assets/images/ui/card_ears.png',
    'assets/images/ui/logo.png',
    'assets/images/ui/stone_open.png',
    'assets/images/ui/stone_locked.png',
    'assets/images/ui/stone_cleared.png',
    'assets/images/ui/btn_yellow.png',
    'assets/images/ui/btn_green.png',
    'assets/images/ui/btn_cream.png',
    'assets/images/ui/bubble.png',
    'assets/images/ui/panel.png',
    'assets/images/bg/board_slab.png',
    'assets/images/ui/loading_track.png',
    'assets/images/bg/meadow_tile.png',
    'assets/images/bg/map_tile.png',
    'assets/images/bg/cream_grid_tile.png',
  ];
}
