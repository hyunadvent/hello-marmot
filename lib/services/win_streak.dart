/// 연속 성공: 새 스테이지를 실패 없이 이어 깬 판 수에 따라, 다음 판을 시작할 때 안전한 칸을 열어 준다.
/// 이미 깬 스테이지를 다시 하는 것은 늘리지도 끊지도 않는다.
abstract final class WinStreak {
  /// 선물 단계: 이만큼 이으면 안전한 칸이 하나씩 늘어난다(1칸 · 2칸 · 3칸).
  static const steps = [2, 4, 6];

  /// 판이 아주 작은 처음 몇 판에는 선물을 주지 않는다.
  static const giftFromStage = 5;

  /// [streak]판을 이었을 때 받는 안전한 칸 수.
  static int cellsFor(int streak) => steps.where((s) => streak >= s).length;

  /// 다음 선물 단계까지 남은 판 수. 이미 가장 높으면 null.
  static int? toNextStep(int streak) {
    for (final s in steps) {
      if (streak < s) return s - streak;
    }
    return null;
  }

  /// [stage]를 시작할 때 열어 줄 칸 수.
  static int giftAt({required int stage, required int highestCleared, required int streak}) =>
      stage > highestCleared && stage >= giftFromStage ? cellsFor(streak) : 0;
}
