"""assets/ 를 읽어 lib/art/art_assets.dart, lib/art/sound_assets.dart 를 만든다.

그림 비율(너비/높이)은 1x 파일에서 잰다. 손으로 고치지 말고 이 스크립트를 다시 돌린다.
실행: python tools/art/gen_dart.py
"""
from __future__ import annotations

import wave

from PIL import Image

from common import ASSETS, IMG, ROOT
from fed_frames import FRAMES as FED_FRAMES

POSES = ("idle", "wave", "alarmed", "hiding", "victory", "sleeping", "eating", "fleeing")
SIZES = ("small", "medium", "large")
MOODS = ("calm", "alarmed", "happy", "eating")


def dim(rel: str) -> tuple[int, int]:
    return Image.open(IMG / f"{rel}.png").size


def asp(rel: str) -> str:
    w, h = dim(rel)
    return f"{w / h:.4f}"


def p(rel: str) -> str:
    return f"'assets/images/{rel}.png'"


def art() -> str:
    pose_aspect = "\n".join(f"    MarmotPose.{po} => {asp(f'marmot/medium_{po}')}," for po in POSES)
    ui = {
        "heartFull": ("ui/heart_full", "하트(찬)"),
        "heartEmpty": ("ui/heart_empty", "하트(빈)"),
        "riceBag": ("ui/rice_bag", "쌀과자 주머니(남은 무게 옆)"),
        "clock": ("ui/clock", "시계"),
        "badgeTimer": ("ui/badge_timer", "타이머 배지 바탕. 글자는 badgeTimerTextRect 안에"),
        "pause": ("ui/pause", "일시정지(둥근 버튼)"),
        "undo": ("ui/undo", "실행 취소(둥근 버튼)"),
        "hint": ("ui/hint", "힌트(둥근 버튼)"),
        "crackerMode": ("ui/cracker_mode", "쌀과자 모드 꺼짐(둥근 버튼)"),
        "crackerModeOn": ("ui/cracker_mode_on", "쌀과자 모드 켜짐(녹색 바탕)"),
        "settings": ("ui/settings", "설정(둥근 버튼)"),
        "lock": ("ui/lock", "자물쇠"),
        "starFull": ("ui/star_full", "별(찬)"),
        "starEmpty": ("ui/star_empty", "별(빈)"),
        "clover": ("ui/clover", "네잎클로버 장식"),
        "sparkle": ("ui/sparkle", "반짝 별(효과)"),
        "pawPointer": ("ui/paw_pointer", "튜토리얼 손가락 안내(왼쪽 위 손끝이 가리킴)"),
        "cardEars": ("ui/card_ears", "카드 머리 장식(마멋 귀). 카드 위 왼편에 아랫변을 맞춰 얹는다"),
        "logo": ("ui/logo", "'헬로우 마멋' 로고"),
        "stoneOpen": ("ui/stone_open", "징검다리 돌(열림). 숫자는 윗면 가운데(세로 46%)"),
        "stoneLocked": ("ui/stone_locked", "징검다리 돌(잠김)"),
        "stoneCleared": ("ui/stone_cleared", "징검다리 돌(깸, 잔디·클로버)"),
    }
    nine = {
        "btnYellow": ("ui/btn_yellow", "주 버튼(출발!) 9-조각", "Rect.fromLTRB(30, 20, 90, 28)"),
        "btnGreen": ("ui/btn_green", "녹색 버튼 9-조각(탭 선택)", "Rect.fromLTRB(30, 20, 90, 28)"),
        "btnCream": ("ui/btn_cream", "크림 버튼 9-조각(보조·탭 꺼짐)", "Rect.fromLTRB(30, 20, 90, 28)"),
        "bubble": ("ui/bubble", "말풍선 9-조각(꼬리 아래 왼쪽)", "Rect.fromLTRB(34, 16, 86, 40)"),
        "panel": ("ui/panel", "크림 카드 9-조각", "Rect.fromLTRB(20, 20, 60, 60)"),
        "boardSlab": ("bg/board_slab", "판 받침(잔디 윗면 + 흙 옆면) 9-조각", "Rect.fromLTRB(20, 20, 80, 80)"),
        "loadingTrack": ("ui/loading_track", "로딩 막대 길(잔디 띠) 9-조각", "Rect.fromLTRB(10, 5, 90, 14)"),
    }
    tiles = {
        "tileOpen": ("tiles/open", "열린 칸(흙바닥) — 숫자를 위에 쓴다"),
        "tileOpenAlt": ("tiles/open_alt", "열린 칸(조금 밝은 흙, 체크무늬용)"),
        "tileStartSparkle": ("tiles/start_sparkle", "시작 칸 반짝이(닫힌 칸 위에 겹침, 깜빡이게)"),
        "tileAwake": ("tiles/awake", "깨어난 칸(흙바닥 + 젖혀 세운 잔디 뚜껑). 위에 peek(size, PeekMood.alarmed)"),
        "tileHole": ("tiles/hole", "도망간 빈 구멍"),
    }
    bg = {
        "meadowTile": ("bg/meadow_tile", "판 둘레 잔디밭(이어 붙이는 무늬, ImageRepeat.repeat)"),
        "mapTile": ("bg/map_tile", "스테이지 지도 풀밭(꽃·클로버, 이어 붙이는 무늬)"),
        "creamGridTile": ("bg/cream_grid_tile", "시트 바탕 크림 격자(이어 붙이는 무늬)"),
    }

    def consts(d):
        out = []
        for k, (rel, doc) in d.items():
            w, h = dim(rel)
            out.append(f"  /// {doc} (1x {w}×{h})\n  static const {k} = {p(rel)};")
        return "\n".join(out)

    nine_s = []
    for k, (rel, doc, rect) in nine.items():
        w, h = dim(rel)
        nine_s.append(f"  /// {doc} (1x {w}×{h})\n  static const {k} = {p(rel)};\n  static const {k}Slice = {rect};")
    all_list = (
        [f"marmot/{s}_{po}" for s in SIZES for po in POSES]
        + [f"marmot/peek_{s}_{m}" for s in SIZES for m in MOODS]
        + [f"marmot/walk_{s}_{i}" for s in SIZES for i in range(4)]
        + [f"marmot/fed_{s}" for s in SIZES]
        + [f"marmot/fed_{s}_{f}" for s in SIZES for f in FED_FRAMES]
        + [f"tiles/closed_{i}" for i in range(3)]
        + [f"tiles/rice_{n}" for n in (1, 2, 3)]
        + [v[0] for v in tiles.values()]
        + [v[0] for v in ui.values()]
        + [v[0] for v in nine.values()]
        + [v[0] for v in bg.values()]
    )
    for rel in all_list:
        assert (IMG / f"{rel}.png").exists(), rel
    all_s = "\n".join(f"    {p(r)}," for r in all_list)
    tw, th = dim("tiles/open")
    bw, bh = dim("ui/badge_timer")
    fed_frames = ", ".join(f"'{f}'" for f in FED_FRAMES)
    return f"""// 이 파일은 tools/art/gen_dart.py 가 만든다. 손으로 고치지 말고 스크립트를 다시 돌린다.
import 'package:flutter/painting.dart';

import 'marmot_sprite.dart';

/// 칸 얼굴(흙구멍에서 상반신을 내민 마멋) 표정.
enum PeekMood {{
  calm, // 기본(진정·발견 전 미리보기)
  alarmed, // 아야! 깜짝 타이머
  happy, // 만세(정답·승리)
  eating, // 쌀과자 먹는 중
}}

/// 그림 에셋 경로. 모든 화면은 이 상수만 쓴다.
///
/// 해상도: 각 폴더의 1x 파일 + `2.0x/`·`3.0x/` 변형이 있어 `Image.asset`이 기기 배율에 맞춰 고른다.
/// 9-조각 그림은 `centerSlice:`에 `...Slice`(1x 논리 좌표)를 넘긴다.
class ArtAssets {{
  ArtAssets._();

  // ---------------------------------------------------------------- 마멋

  /// 마멋 전신. 덩치 3종은 포즈마다 같은 캔버스·같은 축척이라 같은 높이로 그리면
  /// 작은 마멋은 작고 동그랗게, 큰 마멋은 넓고 빵빵하게 보인다(바닥 가운데 정렬).
  static String marmot(MarmotSize size, MarmotPose pose) =>
      'assets/images/marmot/${{size.name}}_${{pose.name}}.png';

  /// 포즈별 그림 비율(너비/높이). 덩치와 상관없이 같다.
  static double marmotAspect(MarmotPose pose) => switch (pose) {{
{pose_aspect}
  }};

  /// 칸 안에 넣는 얼굴(흙구멍에서 내민 상반신, 정사각 1x 64). 칸 크기 그대로 겹쳐 그린다.
  static String peek(MarmotSize size, PeekMood mood) =>
      'assets/images/marmot/peek_${{size.name}}_${{mood.name}}.png';

  /// 쌀과자를 받고 나온 마멋(정사각 1x 64, 잔디 없이 마멋만). 쥔 쌀과자 수 = 무게.
  static String fed(MarmotSize size) => 'assets/images/marmot/fed_${{size.name}}.png';

  /// 먹은 마멋 움직임 프레임(정사각 1x 64, [fed]와 같은 칸 위치·배 숫자). [fedFrames] 이름 하나.
  static String fedFrame(MarmotSize size, String frame) => 'assets/images/marmot/fed_${{size.name}}_$frame.png';
  static const fedFrames = [{fed_frames}];

  /// 로딩 화면 걷기 프레임(옆모습, 오른쪽을 봄). 0~3을 0.15초 간격으로 돌린다.
  static String walk(MarmotSize size, int frame) =>
      'assets/images/marmot/walk_${{size.name}}_${{frame % walkFrames}}.png';
  static const walkFrames = 4;
  static const walkAspect = {asp('marmot/walk_medium_0')};

  // ---------------------------------------------------------------- 칸 ({tw}×{th} 정사각)

  /// 닫힌 칸(잔디 덩어리) 3가지 무늬. 같은 판에서 섞어 쓴다.
  static const tileClosed = [
    'assets/images/tiles/closed_0.png',
    'assets/images/tiles/closed_1.png',
    'assets/images/tiles/closed_2.png',
  ];

  /// 칸 위치로 닫힌 칸 무늬 고르기(판을 다시 그려도 같은 무늬).
  static String tileClosedAt(int row, int col) =>
      tileClosed[(row * 7 + col * 13 + row * col) % tileClosed.length];

{consts(tiles)}

  /// 칸 위 쌀과자 1·2·3개.
  static String rice(int count) => 'assets/images/tiles/rice_${{count.clamp(1, 3)}}.png';

  // ---------------------------------------------------------------- UI

{consts(ui)}

  /// 타이머 배지에서 글자를 쓸 자리(1x 논리 좌표, 배지 {bw}×{bh} 기준).
  static const badgeTimerTextRect = Rect.fromLTRB(40, 4, 94, 34);

{chr(10).join(nine_s)}

  // ---------------------------------------------------------------- 바탕

{consts(bg)}

  /// 로딩 화면에서 미리 읽을 그림 전부.
  static const all = <String>[
{all_s}
  ];
}}
"""


SOUNDS = {
    "button": ("sfx_button", "버튼 탭(나무 똑)"),
    "reveal": ("sfx_reveal", "칸 열기(풀 부스럭)"),
    "place": ("sfx_place", "쌀과자 놓기(뾱)"),
    "pickup": ("sfx_pickup", "쌀과자 회수(쏙)"),
    "eat": ("sfx_eat", "먹이기(오물오물)"),
    "alarm": ("sfx_alarm", "마멋 깨어남(깜짝)"),
    "calm": ("sfx_calm", "진정 성공(따뜻한 종 두 음)"),
    "flee": ("sfx_flee", "도망(다다닥 + 휙)"),
    "heartLose": ("sfx_heart_lose", "하트 잃음(퉁)"),
    "star": ("sfx_star", "별 획득(반짝)"),
    "win": ("sfx_win", "승리 징글"),
    "sweep": ("sfx_sweep", "마지막 마멋 뒤 남은 칸이 촤르르 열림(올라가는 마림바)"),
    "lose": ("sfx_lose", "실패(처지는 네 음)"),
    "combo1": ("sfx_combo_1", "연속으로 먹이기 1번째(한 음씩 올라감)"),
    "combo2": ("sfx_combo_2", "연속으로 먹이기 2번째(한 음씩 올라감)"),
    "combo3": ("sfx_combo_3", "연속으로 먹이기 3번째(한 음씩 올라감)"),
    "combo4": ("sfx_combo_4", "연속으로 먹이기 4번째(한 음씩 올라감)"),
    "combo5": ("sfx_combo_5", "연속으로 먹이기 5번째(한 음씩 올라감)"),
    "combo6": ("sfx_combo_6", "연속으로 먹이기 6번째(한 음씩 올라감)"),
    "combo7": ("sfx_combo_7", "연속으로 먹이기 7번째(한 음씩 올라감)"),
    "combo8": ("sfx_combo_8", "연속으로 먹이기 8번째(한 음씩 올라감)"),
    "revealMany": ("sfx_reveal_many", "여러 칸 열기(또르르 오르는 마림바)"),
    "peek": ("sfx_peek", "숫자를 톡(둘레 덤불이 살랑)"),
    "star1": ("sfx_star_1", "결과 첫째 별"),
    "star2": ("sfx_star_2", "결과 둘째 별"),
    "star3": ("sfx_star_3", "결과 셋째 별(화음)"),
    "finale": ("sfx_finale", "모두 찾음(빰빠밤)"),
    "friend": ("sfx_friend", "새 친구 등장(똑똑, 뾰로롱)"),
    "gift": ("sfx_gift", "선물 받기(짤랑)"),
}


def sound() -> str:
    lines = []
    for k, (f, doc) in SOUNDS.items():
        with wave.open(str(ASSETS / "audio" / f"{f}.wav")) as w:
            d = w.getnframes() / w.getframerate()
        lines.append(f"  /// {doc}, {d:.2f}초\n  static const {k} = 'audio/{f}.wav';")
    bgm = []
    for k, f, doc in (("bgmNormal", "bgm_normal", "배경음 보통(104 BPM)"), ("bgmFast", "bgm_fast", "배경음 빠름(140 BPM, 깜짝 타이머 동안)")):
        with wave.open(str(ASSETS / "audio" / f"{f}.wav")) as w:
            d = w.getnframes() / w.getframerate()
        bgm.append(f"  /// {doc}, {d:.2f}초 — 끝과 처음이 이어지게 만들어 ReleaseMode.loop 로 반복\n  static const {k} = 'audio/{f}.wav';")
    names = ", ".join(SOUNDS.keys())
    return f"""// 이 파일은 tools/art/gen_dart.py 가 만든다. 손으로 고치지 말고 스크립트를 다시 돌린다.

/// 소리 에셋 경로. audioplayers `AssetSource`에 그대로 넘기는 `assets/` 기준 상대 경로다.
/// (`Image.asset`처럼 전체 경로가 필요하면 [full].) 모두 22050Hz 16bit 모노 WAV.
class SoundAssets {{
  SoundAssets._();

{chr(10).join(lines)}

{chr(10).join(bgm)}

  /// 효과음 전부(미리 읽기용).
  static const effects = <String>[{names}];

  /// 미리 읽을 소리 전부.
  static const all = <String>[...effects, bgmNormal, bgmFast];

  /// `assets/` 를 붙인 전체 경로.
  static String full(String path) => 'assets/$path';
}}
"""


def main() -> None:
    (ROOT / "lib" / "art" / "art_assets.dart").write_text(art(), encoding="utf-8", newline="\n")
    (ROOT / "lib" / "art" / "sound_assets.dart").write_text(sound(), encoding="utf-8", newline="\n")
    print("lib/art/art_assets.dart, lib/art/sound_assets.dart 작성")


if __name__ == "__main__":
    main()
