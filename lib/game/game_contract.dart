/// 앱 껍데기(로비·지도)와 게임 화면 사이의 약속. 모든 세션이 읽기만 한다.
/// 바꿔야 하면 계획서의 "공용 파일 변경" 규칙을 따른다.
library;

/// 무한 모드 난이도. 수치는 기획서 "난이도와 스테이지 구성" 표.
enum Difficulty {
  sprout('새싹', 8, 8, 6, 2, 0),
  field('들판', 10, 12, 8, 6, 4),
  forest('큰 숲', 12, 16, 10, 12, 10);

  const Difficulty(this.label, this.cols, this.rows, this.small, this.medium, this.large);
  final String label;
  final int cols;
  final int rows;
  final int small;
  final int medium;
  final int large;
}

/// 어떤 판을 할지.
sealed class GameLaunch {
  const GameLaunch();
}

/// 튜토리얼 1~3단계 (1: 킁킁 숫자, 2: 덩치 조합, 3: 깜짝 타이머).
class TutorialLaunch extends GameLaunch {
  const TutorialLaunch(this.step);
  final int step;
}

/// 스테이지 지도의 징검다리 스테이지 (1부터).
class StageLaunch extends GameLaunch {
  const StageLaunch(this.stage);
  final int stage;
}

/// 오늘의 마멋: 날짜마다 모두에게 같은 판 하나.
class DailyLaunch extends GameLaunch {
  DailyLaunch(DateTime date) : date = DateTime(date.year, date.month, date.day);

  /// 그 판의 날짜(시각은 버린다).
  final DateTime date;
}

/// 무한 모드.
class EndlessLaunch extends GameLaunch {
  const EndlessLaunch(this.difficulty);
  final Difficulty difficulty;
}

/// 결과 화면에서 고른 다음 행동.
enum NextAction { next, retry, toMap }

/// 게임 화면이 끝나면 `Navigator.pop(context, GameOutcome)`으로 돌려준다.
/// 판을 중간에 나가면 `cleared: false, stars: 0`.
class GameOutcome {
  const GameOutcome({
    required this.launch,
    required this.cleared,
    required this.stars,
    required this.score,
    required this.seconds,
    required this.fedMarmots,
    required this.nextAction,
    this.bestCombo = 0,
    this.beatPar = false,
  });

  final GameLaunch launch;
  final bool cleared;
  final int stars; // 0~3
  final int score;
  final int seconds;
  final Map<int, int> fedMarmots; // 무게 → 정확히 먹인 수 (도감·기록용)
  final NextAction nextAction;

  /// 틀리지 않고 이어 먹인 가장 긴 수, 기준 시간 안에 깼는지(오늘 할 일용).
  final int bestCombo;
  final bool beatPar;
}
