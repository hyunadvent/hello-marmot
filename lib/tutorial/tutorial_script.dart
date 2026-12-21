/// 튜토리얼 1~3단계 대본. 판은 엔진의 `tutorialDef(step)`(손으로 만든 고정 판)을 쓴다.
library;

import '../art/marmot_sprite.dart';
import '../game/engine/engine.dart';
import '../game/ui/game_controller.dart';
import '../game/ui/game_input.dart';

/// 손가락이 가리킬 HUD 자리.
enum HudSpot { pouch, hearts, riceMode, pass, hint }

/// 손가락이 가리킬 곳: 칸 하나 또는 HUD 자리.
class TutorialTarget {
  const TutorialTarget.cell(int this.cell) : hud = null;
  const TutorialTarget.hud(HudSpot this.hud) : cell = null;
  final int? cell;
  final HudSpot? hud;
}

/// 대본 한 줄. [allow]가 없으면 "다음"을 눌러 넘기는 설명이고,
/// 있으면 그 동작만 받으며 [done]이 참이 되면 다음 줄로 간다.
class TutorialLine {
  const TutorialLine(
    this.text, {
    this.pose = MarmotPose.wave,
    this.target,
    this.allow,
    this.done,
    this.skipIf,
    this.finish = false,
    this.watchFlee = false,
  });

  final String text;
  final MarmotPose pose;
  final TutorialTarget? Function(GameController c)? target;
  final bool Function(GameInput input, GameController c)? allow;
  final bool Function(GameController c)? done;

  /// 이 줄에 들어왔을 때 이미 참이면 건너뛴다.
  final bool Function(GameController c)? skipIf;

  /// "다음"을 누르면 튜토리얼 단계를 마친다.
  final bool finish;

  /// 이 줄에서 마멋이 도망가면 "다시 해 보자"를 띄운다.
  final bool watchFlee;

  bool get isExplain => allow == null;
}

TutorialTarget? Function(GameController) _cell(int cell) => (_) => TutorialTarget.cell(cell);
TutorialTarget? Function(GameController) _hud(HudSpot s) => (_) => TutorialTarget.hud(s);

/// 그 칸들에 쌀과자를 놓는 동작(길게 누르기 메뉴·쌀과자 모드)만 받는다.
bool Function(GameInput, GameController) _cookiesOn(Set<int> cells) =>
    (input, c) => switch (input) {
      CookiesInput(:final cell) => cells.contains(cell),
      MenuInput(:final cell) => cells.contains(cell),
      ToggleModeInput() => true,
      _ => false,
    };

bool Function(GameInput, GameController) _openOnly(int cell) => (input, c) => input is OpenInput && input.cell == cell;

bool _started(GameController c) => c.started;

/// [step] 단계(1~3) 대본.
List<TutorialLine> tutorialScript(int step) {
  final def = tutorialDef(step);
  final cols = def.rows.first.length;
  int at(int col, int row) => row * cols + col;
  final start = at(def.startCol, def.startRow);

  switch (step) {
    case 1:
      final corner = at(0, 0), far = at(4, 4), one = at(1, 1);
      return [
        const TutorialLine('안녕! 나는 마멋 길잡이야.\n잔디 아래에 마멋 친구들이 숨어서 자고 있어.'),
        TutorialLine(
          '반짝이는 칸을 눌러 열어 봐.\n시작 칸 둘레에는 마멋이 없어서 안전해!',
          pose: MarmotPose.idle,
          target: _cell(start),
          allow: _openOnly(start),
          done: _started,
        ),
        TutorialLine('열린 칸의 숫자는 킁킁 숫자야.\n둘레 8칸에 숨은 마멋 무게를 더한 값이지.', pose: MarmotPose.idle, target: _cell(one)),
        const TutorialLine('숫자가 0인 칸은 둘레를 저절로 열어 줘.\n그래서 한 번에 넓게 열렸어!', pose: MarmotPose.victory),
        TutorialLine('이 1을 봐. 닫힌 이웃은 왼쪽 위 한 칸뿐이야.\n거기에 작은 마멋(무게 1)이 있다는 뜻!', target: _cell(one)),
        TutorialLine(
          '왼쪽 위 칸을 꾹 길게 눌러 봐.\n쌀과자 메뉴가 뜨면 1개를 골라 줘!',
          pose: MarmotPose.idle,
          target: _cell(corner),
          allow: _cookiesOn({corner}),
          done: (c) => c.cookiesAt(corner) == 1,
        ),
        TutorialLine('냠냠! 마멋 무게에 맞게 주면\n바로 나와서 쌀과자를 먹어.', pose: MarmotPose.eating, target: _cell(corner)),
        TutorialLine(
          '잘했어! 이번엔 아래의 쌀과자 모드를 켜 봐.\n켜 두면 칸을 누를 때 쌀과자가 놓여.',
          pose: MarmotPose.victory,
          target: _hud(HudSpot.riceMode),
          allow: (input, c) => input is ToggleModeInput && !c.riceMode,
          done: (c) => c.riceMode,
          skipIf: (c) => c.riceMode,
        ),
        TutorialLine(
          '오른쪽 아래 구석에도 작은 마멋이 있어.\n그 칸을 눌러 쌀과자 1개를 놓아 줘!',
          pose: MarmotPose.idle,
          target: _cell(far),
          allow: _cookiesOn({far}),
          done: (c) => c.cookiesAt(far) == 1,
        ),
        const TutorialLine('쌀과자는 한 번 놓으면 되돌릴 수 없어.\n모두 먹였으니 1단계 끝!', pose: MarmotPose.victory, finish: true),
      ];
    case 2:
      final a = at(0, 4), b = at(0, 5), mid = at(4, 4), one = at(0, 3), two = at(1, 4), two2 = at(3, 3);
      final empties = {at(5, 4), at(4, 5), at(5, 5)};
      return [
        const TutorialLine('이번엔 마멋이 여러 마리야.\n숫자 여러 개를 이어 보면 자리를 찾을 수 있어.'),
        TutorialLine(
          '먼저 반짝이는 시작 칸을 열어 줘.',
          pose: MarmotPose.idle,
          target: _cell(start),
          allow: _openOnly(start),
          done: _started,
        ),
        TutorialLine('위의 쌀과자 주머니는 숨은 마멋에게\n아직 줄 쌀과자 수야. 지금은 3개!', target: _hud(HudSpot.pouch)),
        TutorialLine('이 2를 봐. 닫힌 이웃이 두 칸이야.\n둘 다 마멋일까, 한 칸만 마멋일까?', pose: MarmotPose.idle, target: _cell(two)),
        TutorialLine(
          '그럼 위의 1을 보자. 닫힌 이웃은 바로 아래 한 칸뿐.\n그 칸에 1, 그럼 2를 채우려면 남은 칸도 1이야!',
          pose: MarmotPose.idle,
          target: _cell(one),
        ),
        TutorialLine(
          '두 칸 모두 작은 마멋이야.\n쌀과자를 1개씩 놓아 봐!',
          pose: MarmotPose.idle,
          target: (c) => TutorialTarget.cell(c.cookiesAt(a) == 1 ? b : a),
          allow: _cookiesOn({a, b}),
          done: (c) => c.cookiesAt(a) == 1 && c.cookiesAt(b) == 1,
        ),
        TutorialLine('이번엔 오른쪽. 이 1의 닫힌 이웃은 한 칸뿐이야.\n그 칸에 작은 마멋이 있어!', target: _cell(two2)),
        TutorialLine(
          '그 칸에도 쌀과자 1개를 놓아 줘.',
          pose: MarmotPose.idle,
          target: _cell(mid),
          allow: _cookiesOn({mid}),
          done: (c) => c.cookiesAt(mid) == 1,
        ),
        TutorialLine(
          '주머니가 0이 됐지? 숨은 마멋을 다 먹였다는 뜻이야.\n그럼 남은 닫힌 칸은 모두 비어 있어!',
          pose: MarmotPose.victory,
          target: _hud(HudSpot.pouch),
        ),
        TutorialLine(
          '남은 빈 칸을 모두 눌러 열어 줘. 빈 칸을 다 열면 판을 깨!\n(쌀과자 모드가 켜져 있으면 먼저 꺼 줘.)',
          pose: MarmotPose.idle,
          target: (c) {
            if (c.riceMode) return const TutorialTarget.hud(HudSpot.riceMode);
            for (final e in empties) {
              if (c.stateAt(e) == CellState.closed) return TutorialTarget.cell(e);
            }
            return null;
          },
          allow: (input, c) => input is ToggleModeInput || (input is OpenInput && empties.contains(input.cell)),
          done: (c) => c.game?.isCleared ?? false,
        ),
        const TutorialLine('잘했어! 숫자를 이어 보고 주머니까지 보면\n마멋 자리를 다 찾을 수 있어. 2단계 끝!', pose: MarmotPose.victory, finish: true),
      ];
    case 3:
      final wake = def.wakeCell!;
      return [
        const TutorialLine('마지막은 조심할 점이야!\n마멋이 자는 칸을 열면 깜짝 놀라 도망가.', pose: MarmotPose.alarmed),
        TutorialLine(
          '먼저 반짝이는 시작 칸을 열어 줘.',
          pose: MarmotPose.idle,
          target: _cell(start),
          allow: _openOnly(start),
          done: _started,
        ),
        TutorialLine(
          '오늘은 연습이니까 일부러 열어 보자.\n이 칸에 마멋이 자고 있어. 눌러 봐!',
          target: _cell(wake),
          allow: _openOnly(wake),
          done: (c) => c.stateAt(wake) != CellState.closed,
        ),
        TutorialLine('앗, 도망갔어! 하트가 하나 줄었지?\n하트를 모두 잃으면 판을 다시 해야 해.', pose: MarmotPose.fleeing, target: _hud(HudSpot.hearts)),
        const TutorialLine('쌀과자 수가 틀려도 마멋은 바로 도망가.\n마멋이 없는 칸에 놓아도 하트를 잃어!', pose: MarmotPose.idle),
        const TutorialLine('숫자를 잘 보고 확실할 때만 놓자!', pose: MarmotPose.idle),
        const TutorialLine('이제 진짜 모험을 떠나자!\n징검다리 1번 돌부터 출발이야.', pose: MarmotPose.victory, finish: true),
      ];
  }
  throw RangeError.range(step, 1, 3, 'step');
}

/// 튜토리얼 판에서 처음 마멋이 도망간 줄이 있는지 보려고 쓰는 도우미.
bool anyFled(GameController c) {
  for (var i = 0; i < c.cellCount; i++) {
    if (c.stateAt(i) == CellState.fled) return true;
  }
  return false;
}
