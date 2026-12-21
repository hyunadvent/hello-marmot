/// 게임 화면이 받는 플레이어 입력. 튜토리얼은 이 입력을 보고 허락하거나 막는다.
library;

sealed class GameInput {
  const GameInput();
}

/// 칸 열기(탭).
class OpenInput extends GameInput {
  const OpenInput(this.cell);
  final int cell;
}

/// 쌀과자 수 정하기(길게 누르기 메뉴, 쌀과자 칸 탭, 쌀과자 모드 탭). [to] 0 = 회수.
class CookiesInput extends GameInput {
  const CookiesInput(this.cell, this.to);
  final int cell;
  final int to;
}

/// 길게 눌러 쌀과자 메뉴 열기.
class MenuInput extends GameInput {
  const MenuInput(this.cell);
  final int cell;
}

/// 숫자 칸 두 번 탭(코드 열기).
class ChordInput extends GameInput {
  const ChordInput(this.cell);
  final int cell;
}

/// 기다리기.
class PassInput extends GameInput {
  const PassInput();
}

class UndoInput extends GameInput {
  const UndoInput();
}

class HintInput extends GameInput {
  const HintInput();
}

/// 쌀과자 모드 켜기·끄기.
class ToggleModeInput extends GameInput {
  const ToggleModeInput();
}

/// 입력을 허락하면 true. 막으면 화면이 "여기를 눌러 줘" 표시를 한다.
typedef InputGate = bool Function(GameInput input);
