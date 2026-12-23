/// 게임 동작이 돌려주는 연출용 이벤트. 일어난 순서대로 목록에 담긴다.
library;

/// 마멋이 깨어난 까닭.
enum WakeCause {
  /// 플레이어가 마멋 칸을 열었다(탭 또는 코드 열기).
  opened,

  /// 이웃 마멋이 도망가며 제대로 못 먹은 마멋이 함께 깼다(연쇄).
  chain,

  /// 마지막 빈 칸까지 연 뒤 쌀과자 양이 틀린 마멋이 깼다.
  wrongAtEnd,

  /// 놓는 순간 판정: 쌀과자 수가 무게와 달랐다.
  wrongCookies,
}

/// 동작이 거절된 까닭. 거절되면 턴은 지나지 않는다.
enum RejectReason {
  /// 판이 끝났거나(클리어·실패) 진행 중이 아니다.
  notPlaying,

  /// 첫 동작은 시작 칸 열기여야 한다.
  mustOpenStart,

  /// 이미 열렸거나 드러난 칸이다.
  notClosed,

  /// 쌀과자가 놓인 칸은 열 수 없다(먼저 회수).
  hasCookies,

  /// 쌀과자 수가 지금과 같다.
  sameCookies,

  /// 쌀과자는 0~3개만.
  badCookieCount,

  /// 코드 열기: 열린 숫자 칸이 아니다.
  notNumber,

  /// 코드 열기: 주변 쌀과자·드러난 마멋 무게 합이 숫자와 다르다.
  chordMismatch,

  /// 코드 열기: 더 열 칸이 없다.
  nothingToOpen,

  /// 실행 취소를 이미 썼다.
  undoUsed,

  /// 실행 취소할 동작이 없거나, 깜짝 타이머가 얽힌 동작이다.
  undoUnavailable,

  /// 깜짝 타이머가 도는 중에는 실행 취소 불가.
  undoDuringTimer,

  /// 이어 하기는 실패한 판에서 판당 1회.
  reviveUnavailable,

  /// 기다리기는 깜짝 타이머가 돌 때만.
  noTimer,

  /// 마멋이 이미 나와 먹은 칸은 쌀과자를 바꿀 수 없다.
  alreadyFed,
}

sealed class GameEvent {
  const GameEvent();
}

/// 동작이 거절됐다(이 이벤트 하나만 온다).
class ActionRejected extends GameEvent {
  const ActionRejected(this.reason);
  final RejectReason reason;
  @override
  String toString() => 'ActionRejected(${reason.name})';
}

/// 빈 칸이 열렸다. [cells]는 연 순서(첫 칸이 누른 칸, 뒤는 0 연쇄).
class CellsOpened extends GameEvent {
  const CellsOpened(this.cells);
  final List<int> cells;
  @override
  String toString() => 'CellsOpened($cells)';
}

/// 마지막 마멋까지 찾아서(먹였거나 도망감) 남은 빈 칸이 모두 저절로 열렸다. 바로 뒤에 [GameCleared]가 온다.
class RestOpened extends GameEvent {
  const RestOpened(this.cells);
  final List<int> cells;
  @override
  String toString() => 'RestOpened($cells)';
}

/// 쌀과자 수가 바뀌었다(0 = 회수).
class CookiesChanged extends GameEvent {
  const CookiesChanged(this.cell, this.from, this.to);
  final int cell;
  final int from;
  final int to;
  @override
  String toString() => 'CookiesChanged($cell: $from→$to)';
}

/// 놓여 있던 쌀과자가 주머니로 돌아왔다(깨어난 마멋 칸, 실패 판정 때 빈 칸).
class CookiesReturned extends GameEvent {
  const CookiesReturned(this.cells);
  final List<int> cells;
  @override
  String toString() => 'CookiesReturned($cells)';
}

/// 마멋이 깨어나 깜짝 타이머가 시작됐다. 덩치([weight])가 공개된다.
class MarmotWoke extends GameEvent {
  const MarmotWoke(this.cell, this.weight, this.cause, this.turnsLeft);
  final int cell;
  final int weight;
  final WakeCause cause;
  final int turnsLeft;
  @override
  String toString() => 'MarmotWoke($cell, w$weight, ${cause.name}, $turnsLeft)';
}

/// 턴이 지나 깜짝 타이머가 줄었다(0이면 바로 뒤에 진정 또는 도망 이벤트).
class TimerTicked extends GameEvent {
  const TimerTicked(this.cell, this.turnsLeft);
  final int cell;
  final int turnsLeft;
  @override
  String toString() => 'TimerTicked($cell, $turnsLeft)';
}

/// 판정 성공: 마멋이 쌀과자를 먹고 다시 잠들었다(−50점).
class MarmotCalmed extends GameEvent {
  const MarmotCalmed(this.cell, this.weight);
  final int cell;
  final int weight;
  @override
  String toString() => 'MarmotCalmed($cell)';
}

/// 숫자로 확정된 칸에 쌀과자가 정확히 놓여 마멋이 나와 먹었다. [fed]는 (칸, 무게).
/// 점수는 클리어 때 "정확히 먹인 마멋"으로 셈한다(감점 없음).
class MarmotFed extends GameEvent {
  const MarmotFed(this.fed);
  final List<(int, int)> fed;
  @override
  String toString() => 'MarmotFed($fed)';
}

/// 판정 실패: 마멋이 도망갔다(하트 −1, −200점). 바로 뒤에 연쇄 [MarmotWoke]가 올 수 있다.
/// 놓는 순간 판정: 마멋이 없는 칸에 쌀과자를 놓았다. 하트 −1, 쌀과자는 돌려받고 그 칸이 열린다
/// (열린 칸은 이어 오는 [CellsOpened]로 알린다).
class EmptyGuessed extends GameEvent {
  const EmptyGuessed(this.cell, this.heartsLeft);
  final int cell;
  final int heartsLeft;
}

class MarmotFled extends GameEvent {
  const MarmotFled(this.cell, this.weight, this.heartsLeft);
  final int cell;
  final int weight;
  final int heartsLeft;
  @override
  String toString() => 'MarmotFled($cell, hearts=$heartsLeft)';
}

/// 판을 깼다.
class GameCleared extends GameEvent {
  const GameCleared(this.stars);
  final int stars;
  @override
  String toString() => 'GameCleared($stars)';
}

/// 연속 성공 선물로 안전한 칸 [cells]를 열어 줬다.
class GiftOpened extends GameEvent {
  const GiftOpened(this.cells);
  final List<int> cells;
  @override
  String toString() => 'GiftOpened($cells)';
}

/// 하트를 모두 잃었다(이어 하기 가능 여부는 [canRevive]).
class GameFailed extends GameEvent {
  const GameFailed(this.canRevive);
  final bool canRevive;
  @override
  String toString() => 'GameFailed(canRevive=$canRevive)';
}

/// 실행 취소가 됐다(화면은 판 전체를 다시 그리면 된다).
class UndoApplied extends GameEvent {
  const UndoApplied();
  @override
  String toString() => 'UndoApplied';
}

/// 이어 하기로 하트 [hearts]개를 받아 다시 시작했다.
class Revived extends GameEvent {
  const Revived(this.hearts);
  final int hearts;
  @override
  String toString() => 'Revived($hearts)';
}
