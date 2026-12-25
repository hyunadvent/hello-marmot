/// 튜토리얼 1~3단계 대본. 판은 엔진의 `tutorialDef(step)`(손으로 만든 고정 판)을 쓴다.
library;

import '../art/marmot_sprite.dart';
import '../game/engine/engine.dart';
import '../game/ui/game_controller.dart';
import '../game/ui/game_input.dart';

/// 손가락이 가리킬 HUD 자리.
enum HudSpot { pouch, hearts, hint }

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

/// 그 칸들에 쌀과자를 놓는 동작(길게 누르기 메뉴)만 받는다.
bool Function(GameInput, GameController) _cookiesOn(Set<int> cells) =>
    (input, c) => switch (input) {
      CookiesInput(:final cell) => cells.contains(cell),
      MenuInput(:final cell) => cells.contains(cell),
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
        const TutorialLine('안녕하세요! 저는 마멋 길잡이예요.\n잔디 아래에서 친구들이 자고 있어요.'),
        TutorialLine(
          '반짝이는 시작 칸을 눌러 열어요.\n그 둘레에는 마멋이 없어 안전해요!',
          pose: MarmotPose.idle,
          target: _cell(start),
          allow: _openOnly(start),
          done: _started,
        ),
        TutorialLine('열린 칸의 숫자는 킁킁 숫자예요.\n둘레 8칸의 마멋 무게를 더했어요.', pose: MarmotPose.idle, target: _cell(one)),
        const TutorialLine('0인 칸은 둘레를 저절로 열어요.\n그래서 한 번에 넓게 열렸어요!', pose: MarmotPose.victory),
        TutorialLine('이 1 둘레에 닫힌 칸은 하나예요.\n거기에 작은 마멋(무게 1)이 있어요!', target: _cell(one)),
        TutorialLine(
          '왼쪽 위 칸을 꾹 길게 눌러요.\n메뉴가 뜨면 쌀과자 1개를 골라요!',
          pose: MarmotPose.idle,
          target: _cell(corner),
          allow: _cookiesOn({corner}),
          done: (c) => c.cookiesAt(corner) == 1,
        ),
        TutorialLine('냠냠! 마멋 무게에 맞게 주면\n바로 나와서 쌀과자를 먹어요.', pose: MarmotPose.eating, target: _cell(corner)),
        TutorialLine(
          '오른쪽 아래에도 작은 마멋이 있어요.\n길게 눌러 쌀과자 1개를 놓아요!',
          pose: MarmotPose.idle,
          target: _cell(far),
          allow: _cookiesOn({far}),
          done: (c) => c.cookiesAt(far) == 1,
        ),
        const TutorialLine('쌀과자는 놓으면 되돌릴 수 없어요.\n모두 먹였으니 1단계 끝!', pose: MarmotPose.victory, finish: true),
      ];
    case 2:
      final a = at(0, 4), b = at(0, 5), mid = at(4, 4), one = at(0, 3), two = at(1, 4), two2 = at(3, 3);
      return [
        const TutorialLine('이번엔 마멋이 여러 마리예요.\n숫자를 이어 보면 찾을 수 있어요.'),
        TutorialLine(
          '먼저 반짝이는 시작 칸을 열어요.',
          pose: MarmotPose.idle,
          target: _cell(start),
          allow: _openOnly(start),
          done: _started,
        ),
        TutorialLine('위의 주머니는 숨은 마멋에게\n아직 줄 쌀과자 수예요. 지금은 3개!', target: _hud(HudSpot.pouch)),
        TutorialLine('이 2 둘레에 닫힌 칸은 둘이에요.\n둘 다 마멋일까요, 하나일까요?', pose: MarmotPose.idle, target: _cell(two)),
        TutorialLine(
          '위의 1은 닫힌 칸이 아래 하나예요.\n그 칸이 1이니까, 2를 채우려면\n남은 칸도 1이에요!',
          pose: MarmotPose.idle,
          target: _cell(one),
        ),
        TutorialLine(
          '두 칸 모두 작은 마멋이에요.\n쌀과자를 1개씩 놓아요!',
          pose: MarmotPose.idle,
          target: (c) => TutorialTarget.cell(c.cookiesAt(a) == 1 ? b : a),
          allow: _cookiesOn({a, b}),
          done: (c) => c.cookiesAt(a) == 1 && c.cookiesAt(b) == 1,
        ),
        TutorialLine('오른쪽 1도 닫힌 칸이 하나예요.\n그 칸에 작은 마멋이 있어요!', target: _cell(two2)),
        TutorialLine(
          '그 칸에도 쌀과자 1개를 놓아요.',
          pose: MarmotPose.idle,
          target: _cell(mid),
          allow: _cookiesOn({mid}),
          done: (c) => c.cookiesAt(mid) == 1,
        ),
        const TutorialLine(
          '마멋을 모두 찾으면\n남은 빈 칸은 저절로 열리고\n판을 깨요!',
          pose: MarmotPose.victory,
        ),
        const TutorialLine('잘했어요! 숫자와 주머니를 보면\n마멋을 다 찾을 수 있어요. 2단계 끝!', pose: MarmotPose.victory, finish: true),
      ];
    case 3:
      final wake = def.wakeCell!;
      return [
        const TutorialLine('마지막은 조심할 점이에요!\n마멋이 자는 칸을 열면 도망가요.', pose: MarmotPose.alarmed),
        TutorialLine(
          '먼저 반짝이는 시작 칸을 열어요.',
          pose: MarmotPose.idle,
          target: _cell(start),
          allow: _openOnly(start),
          done: _started,
        ),
        TutorialLine(
          '연습이니까 일부러 열어 볼까요?\n마멋이 자는 이 칸을 눌러요!',
          target: _cell(wake),
          allow: _openOnly(wake),
          done: (c) => c.stateAt(wake) != CellState.closed,
        ),
        TutorialLine('앗, 도망가고 하트가 하나 줄었어요.\n모두 잃으면 판을 다시 해야 해요.', pose: MarmotPose.fleeing, target: _hud(HudSpot.hearts)),
        const TutorialLine('쌀과자 수가 틀려도 도망가요.\n빈 칸에 놓아도 하트를 잃어요!', pose: MarmotPose.idle),
        const TutorialLine('숫자를 잘 보고 확실할 때만 놓아요!', pose: MarmotPose.idle),
        const TutorialLine('이제 진짜 모험을 떠나요!\n징검다리 1번 돌부터 출발해요.', pose: MarmotPose.victory, finish: true),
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
