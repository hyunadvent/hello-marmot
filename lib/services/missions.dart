import 'dart:math';

import '../game/game_contract.dart';
import 'daily_progress.dart';

/// 오늘 할 일의 종류.
enum MissionKind {
  feed,
  clear,
  perfect,
  combo,
  fast,
  daily,
  endless;

  String text(int goal) => switch (this) {
    feed => '마멋 $goal마리 먹이기',
    clear => '$goal판 깨기',
    perfect => goal == 1 ? '하트를 지키며 한 판 깨기' : '하트를 지키며 $goal판 깨기',
    combo => '안 틀리고 $goal마리 이어 먹이기',
    fast => '기준 시간 안에 깨기',
    daily => '오늘의 마멋 깨기',
    endless => '무한 모드 한 판 깨기',
  };
}

/// 오늘 할 일 하나.
class Mission {
  Mission(this.kind, this.goal, {this.count = 0, this.claimed = false});
  final MissionKind kind;
  final int goal;
  int count;

  /// 별을 받았는지.
  bool claimed;

  bool get done => count >= goal;
  bool get ready => done && !claimed;
  String get text => kind.text(goal);

  Map<String, dynamic> toJson() => {'kind': kind.name, 'goal': goal, 'count': count, 'claimed': claimed};

  static Mission? fromJson(Map<String, dynamic> j) {
    for (final k in MissionKind.values) {
      if (k.name == j['kind']) {
        return Mission(k, j['goal'] as int? ?? 1, count: j['count'] as int? ?? 0, claimed: j['claimed'] as bool? ?? false);
      }
    }
    return null;
  }
}

/// 날마다 바뀌는 할 일 셋. 하나마다 별 하나, 셋을 다 하면 선물 상자(별 [chestStars]개).
class MissionBoard {
  MissionBoard({this.day = '', List<Mission>? missions, this.chestClaimed = false}) : missions = missions ?? [];

  static const starsEach = 1;
  static const chestStars = 3;

  /// 목록을 뽑은 날(`yyyy-MM-dd`).
  String day;
  final List<Mission> missions;
  bool chestClaimed;

  bool get allClaimed => missions.isNotEmpty && missions.every((m) => m.claimed);
  bool get chestReady => allClaimed && !chestClaimed;

  /// 지금 받을 수 있는 선물 수.
  int get readyCount => missions.where((m) => m.ready).length + (chestReady ? 1 : 0);

  /// 날이 바뀌었으면 새로 뽑는다. 뽑았으면 true. 아직 열리지 않은 놀이는 넣지 않는다.
  bool roll(DateTime now, {required bool dailyOpen, required bool endlessOpen}) {
    final key = DailyProgress.keyOf(now);
    if (day == key && missions.isNotEmpty) return false;
    // 시계를 거꾸로 돌려 다시 받는 일은 막는다.
    if (missions.isNotEmpty && key.compareTo(day) < 0) return false;
    day = key;
    chestClaimed = false;
    final r = Random(now.year * 10000 + now.month * 100 + now.day);
    T pick<T>(List<T> l) => l[r.nextInt(l.length)];
    missions
      ..clear()
      ..add(
        dailyOpen ? Mission(MissionKind.daily, 1) : Mission(MissionKind.clear, 2),
      ) // 첫째: 하루에 한 번 들르게
      ..add(Mission(MissionKind.feed, pick(dailyOpen ? const [15, 20, 25] : const [8, 10])))
      ..add(
        pick([
          Mission(MissionKind.perfect, 1),
          Mission(MissionKind.combo, dailyOpen ? 7 : 4),
          if (dailyOpen) Mission(MissionKind.fast, 1),
          if (endlessOpen) Mission(MissionKind.endless, 1),
        ]),
      );
    return true;
  }

  /// 끝난 판 하나를 반영하고, 이번에 새로 다 한 일들을 돌려준다.
  List<Mission> apply(GameOutcome o) {
    final fresh = <Mission>[];
    for (final m in missions) {
      final was = m.done;
      final add = switch (m.kind) {
        MissionKind.feed => o.fedMarmots.values.fold(0, (a, b) => a + b),
        MissionKind.clear => o.cleared ? 1 : 0,
        MissionKind.perfect => o.cleared && o.stars >= 3 ? 1 : 0,
        MissionKind.fast => o.cleared && o.beatPar ? 1 : 0,
        MissionKind.daily => o.cleared && o.launch is DailyLaunch ? 1 : 0,
        MissionKind.endless => o.cleared && o.launch is EndlessLaunch ? 1 : 0,
        MissionKind.combo => 0,
      };
      m.count = m.kind == MissionKind.combo ? max(m.count, o.bestCombo) : m.count + add;
      m.count = min(m.goal, m.count);
      if (!was && m.done) fresh.add(m);
    }
    return fresh;
  }

  Map<String, dynamic> toJson() => {
    'day': day,
    'missions': [for (final m in missions) m.toJson()],
    'chest': chestClaimed,
  };

  factory MissionBoard.fromJson(Map<String, dynamic> j) => MissionBoard(
    day: j['day'] as String? ?? '',
    missions: [
      for (final m in (j['missions'] as List? ?? []))
        if (Mission.fromJson((m as Map).cast<String, dynamic>()) case final x?) x,
    ],
    chestClaimed: j['chest'] as bool? ?? false,
  );
}
