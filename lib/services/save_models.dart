import 'dart:math';

import '../app/app_constants.dart';
import 'burrow.dart';
import 'daily_progress.dart';
import 'friends.dart';
import 'missions.dart';

/// 설정값.
class GameSettings {
  const GameSettings({
    this.bgm = true,
    this.sfx = true,
    this.haptic = true,
    this.dimRemaining = true,
  });

  final bool bgm;
  final bool sfx;
  final bool haptic;

  /// 남은 무게가 0인 숫자를 옅게 보기.
  final bool dimRemaining;

  GameSettings copyWith({
    bool? bgm,
    bool? sfx,
    bool? haptic,
    bool? dimRemaining,
  }) =>
      GameSettings(
        bgm: bgm ?? this.bgm,
        sfx: sfx ?? this.sfx,
        haptic: haptic ?? this.haptic,
        dimRemaining: dimRemaining ?? this.dimRemaining,
      );

  Map<String, dynamic> toJson() => {
        'bgm': bgm,
        'sfx': sfx,
        'haptic': haptic,
        'dimRemaining': dimRemaining,
      };

  factory GameSettings.fromJson(Map<String, dynamic> j) => GameSettings(
        bgm: j['bgm'] as bool? ?? true,
        sfx: j['sfx'] as bool? ?? true,
        haptic: j['haptic'] as bool? ?? true,
        dimRemaining: j['dimRemaining'] as bool? ?? true,
      );
}

/// 최근 판 결과 한 줄.
class PlayRecord {
  const PlayRecord({
    required this.title,
    required this.cleared,
    required this.stars,
    required this.score,
    required this.seconds,
    required this.at,
  });

  final String title; // 예: "스테이지 3", "무한 모드 · 들판"
  final bool cleared;
  final int stars;
  final int score;
  final int seconds;
  final DateTime at;

  Map<String, dynamic> toJson() => {
        'title': title,
        'cleared': cleared,
        'stars': stars,
        'score': score,
        'seconds': seconds,
        'at': at.toIso8601String(),
      };

  factory PlayRecord.fromJson(Map<String, dynamic> j) => PlayRecord(
        title: j['title'] as String? ?? '',
        cleared: j['cleared'] as bool? ?? false,
        stars: j['stars'] as int? ?? 0,
        score: j['score'] as int? ?? 0,
        seconds: j['seconds'] as int? ?? 0,
        at: DateTime.tryParse(j['at'] as String? ?? '') ?? DateTime.now(),
      );
}

/// 스테이지·오늘의 마멋 별과 따로 세는 굴 꾸미기 별. "쓸 수 있는 별"에만 더한다.
class BonusStars {
  BonusStars({this.total = 0, this.endlessDay = '', this.endlessCount = 0});

  /// 무한 모드로 하루에 받을 수 있는 별.
  static const endlessPerDay = 3;

  /// 지금까지 받은 별 전부.
  int total;

  /// 무한 모드 별을 마지막으로 받은 날(`yyyy-MM-dd`)과 그날 받은 수.
  String endlessDay;
  int endlessCount;

  int endlessOn(DateTime day) => endlessDay == DailyProgress.keyOf(day) ? endlessCount : 0;
  int endlessLeft(DateTime day) => endlessPerDay - endlessOn(day);

  /// 무한 모드 한 판을 깼다. 하루치가 남았으면 별 하나를 받고 true.
  bool addEndless(DateTime day) {
    if (endlessLeft(day) <= 0) return false;
    endlessCount = endlessOn(day) + 1;
    endlessDay = DailyProgress.keyOf(day);
    total++;
    return true;
  }

  Map<String, dynamic> toJson() => {'total': total, 'endlessDay': endlessDay, 'endlessCount': endlessCount};

  factory BonusStars.fromJson(Map<String, dynamic> j) => BonusStars(
    total: j['total'] as int? ?? 0,
    endlessDay: j['endlessDay'] as String? ?? '',
    endlessCount: j['endlessCount'] as int? ?? 0,
  );
}

/// 한 판을 잘 깨서 받는 추가 별: 힌트 없이 깸 1개, 한 번에 깸 1개.
class SkillStars {
  const SkillStars({this.noHint = false, this.firstTry = false});
  final bool noHint;
  final bool firstTry;

  /// 한 판에서 받을 수 있는 가장 많은 추가 별.
  static const most = 2;

  int get count => (noHint ? 1 : 0) + (firstTry ? 1 : 0);

  /// 결과 창에 보일 말. 받은 것이 없으면 null.
  String? get note => switch ((noHint, firstTry)) {
    (true, true) => '힌트 없이 한 번에 깼어요! 추가 별 2개',
    (true, false) => '힌트 없이 깼어요! 추가 별 1개',
    (false, true) => '한 번에 깼어요! 추가 별 1개',
    _ => null,
  };
}

/// 추가 별을 줄지 정하려고 적어 두는 것.
class SkillBook {
  SkillBook({Set<int>? noHint, Map<String, int>? starts}) : noHint = noHint ?? {}, starts = starts ?? {};

  /// 힌트 없이 깨서 별을 받은 스테이지.
  final Set<int> noHint;

  /// 아직 못 깬 판을 처음부터 시작한 횟수(스테이지 번호 또는 오늘의 마멋 날짜). 깨면 지운다.
  final Map<String, int> starts;

  Map<String, dynamic> toJson() => {'noHint': noHint.toList(), 'starts': starts};

  factory SkillBook.fromJson(Map<String, dynamic> j) => SkillBook(
    noHint: {for (final n in j['noHint'] as List? ?? const []) (n as num).toInt()},
    starts: {for (final e in (j['starts'] as Map? ?? const {}).entries) '${e.key}': (e.value as num).toInt()},
  );
}

Map<int, int> _intMap(Object? raw) {
  if (raw is! Map) return {};
  return {for (final e in raw.entries) int.parse('${e.key}'): (e.value as num).toInt()};
}

/// 저장되는 모든 것.
class SaveData {
  SaveData({
    this.playerName = '마멋 친구',
    this.exp = 0,
    this.tutorialDone = false,
    this.winStreak = 0,
    this.settings = const GameSettings(),
    Map<int, int>? stageStars,
    Map<int, int>? stageBest,
    Map<String, int>? endlessBest,
    Map<int, int>? dex,
    List<PlayRecord>? records,
    DailyProgress? daily,
    BurrowData? burrow,
    BonusStars? bonus,
    FriendBook? friends,
    MissionBoard? missions,
    SkillBook? skill,
  })  : stageStars = stageStars ?? {},
        stageBest = stageBest ?? {},
        endlessBest = endlessBest ?? {},
        dex = dex ?? {},
        records = records ?? [],
        daily = daily ?? DailyProgress(),
        burrow = burrow ?? BurrowData(),
        bonus = bonus ?? BonusStars(),
        friends = friends ?? FriendBook(),
        missions = missions ?? MissionBoard(),
        skill = skill ?? SkillBook();

  String playerName;
  int exp;
  bool tutorialDone;

  /// 새 스테이지를 실패 없이 이어 깬 판 수([WinStreak]).
  int winStreak;
  GameSettings settings;

  /// 스테이지 번호 → 별(1~3). 깬 스테이지만 들어 있다.
  final Map<int, int> stageStars;

  /// 스테이지 번호 → 최고 점수.
  final Map<int, int> stageBest;

  /// 난이도 이름(`Difficulty.name`) → 최고 점수.
  final Map<String, int> endlessBest;

  /// 마멋 무게(1·2·3) → 정확히 먹인 수.
  final Map<int, int> dex;

  /// 최신이 맨 앞.
  final List<PlayRecord> records;

  /// 오늘의 마멋 기록.
  final DailyProgress daily;

  /// 마멋 굴에 모은 가구.
  final BurrowData burrow;

  /// 무한 모드와 오늘의 마멋 도장으로 받은 굴 꾸미기 별.
  final BonusStars bonus;

  /// 만난 마멋 친구들.
  final FriendBook friends;

  /// 오늘 할 일.
  final MissionBoard missions;

  /// 힌트 없이·한 번에 깬 기록.
  final SkillBook skill;

  /// 한 판으로 얻는 경험치.
  static int expFor({required bool cleared, required int stars}) => cleared ? 30 + stars * 10 : 5;

  int get level => 1 + exp ~/ AppConstants.expPerLevel;
  double get levelProgress => (exp % AppConstants.expPerLevel) / AppConstants.expPerLevel;
  int get totalStars => stageStars.values.fold(0, (a, b) => a + b);

  /// 지금까지 얻은 별 전부(스테이지 + 오늘의 마멋 + 굴 꾸미기 별).
  int get earnedStars => totalStars + daily.stars.values.fold<int>(0, (a, b) => a + b) + bonus.total;

  /// 굴 꾸미기에 쓸 수 있는 별.
  int get spendableStars {
    final n = earnedStars - burrow.spent - friends.spent;
    return n < 0 ? 0 : n;
  }

  /// 다음 가구나 방까지 모자란 별. [cost]만큼 먼저 쓰고 난 뒤로 센다. 살 것이 없으면 null.
  int? starsToGoal([int cost = 0]) {
    final g = burrow.goal;
    return g == null ? null : max(0, g.price - (spendableStars - cost));
  }

  /// 도장 전용 가구를 살 수 있는 도장(찍은 도장 - 쓴 도장). 도장판의 도장은 줄지 않는다.
  int get spendableStamps {
    final n = daily.stampCount - burrow.stampsSpent;
    return n < 0 ? 0 : n;
  }

  /// 다음에 살 도장 전용 가구. 다 샀거나 남은 것이 아직 열지 않은 방의 것이면 null.
  BurrowItem? get nextStampItem => burrow.nextStampItem;

  /// [i]를 살 값에서 모자란 만큼(별 가구는 별, 도장 가구는 도장). 살 수 있으면 0.
  int shortFor(BurrowItem i) {
    final n = i.isStamp ? i.stamps - spendableStamps : i.price - spendableStars;
    return n < 0 ? 0 : n;
  }

  /// 깬 가장 높은 스테이지(없으면 0).
  int get highestCleared =>
      stageStars.keys.fold(0, (a, b) => a > b ? a : b);

  /// 지금 열려 있는 가장 높은 스테이지(깬 것 다음 돌).
  int get currentStage => (highestCleared + 1).clamp(1, AppConstants.stageCount);

  bool get endlessUnlocked => highestCleared >= AppConstants.endlessUnlockStage;

  bool get dailyUnlocked => highestCleared >= AppConstants.dailyUnlockStage;

  bool get burrowUnlocked => highestCleared >= AppConstants.burrowUnlockStage;

  Map<String, dynamic> toJson() => {
        'v': 1,
        'playerName': playerName,
        'exp': exp,
        'tutorialDone': tutorialDone,
        'winStreak': winStreak,
        'settings': settings.toJson(),
        'stageStars': stageStars.map((k, v) => MapEntry('$k', v)),
        'stageBest': stageBest.map((k, v) => MapEntry('$k', v)),
        'endlessBest': endlessBest,
        'dex': dex.map((k, v) => MapEntry('$k', v)),
        'records': records.map((r) => r.toJson()).toList(),
        'daily': daily.toJson(),
        'burrow': burrow.toJson(),
        'bonus': bonus.toJson(),
        'friends': friends.toJson(),
        'missions': missions.toJson(),
        'skill': skill.toJson(),
      };

  factory SaveData.fromJson(Map<String, dynamic> j) => SaveData(
        playerName: j['playerName'] as String? ?? '마멋 친구',
        exp: j['exp'] as int? ?? 0,
        tutorialDone: j['tutorialDone'] as bool? ?? false,
        winStreak: j['winStreak'] as int? ?? 0,
        settings: GameSettings.fromJson(
            (j['settings'] as Map?)?.cast<String, dynamic>() ?? {}),
        stageStars: _intMap(j['stageStars']),
        stageBest: _intMap(j['stageBest']),
        endlessBest: {
          for (final e in ((j['endlessBest'] as Map?) ?? {}).entries)
            '${e.key}': (e.value as num).toInt()
        },
        dex: _intMap(j['dex']),
        records: [
          for (final r in (j['records'] as List? ?? []))
            PlayRecord.fromJson((r as Map).cast<String, dynamic>())
        ],
        daily: DailyProgress.fromJson((j['daily'] as Map?)?.cast<String, dynamic>() ?? {}),
        burrow: BurrowData.fromJson((j['burrow'] as Map?)?.cast<String, dynamic>() ?? {}),
        bonus: BonusStars.fromJson((j['bonus'] as Map?)?.cast<String, dynamic>() ?? {}),
        friends: FriendBook.fromJson((j['friends'] as Map?)?.cast<String, dynamic>() ?? {}),
        missions: MissionBoard.fromJson((j['missions'] as Map?)?.cast<String, dynamic>() ?? {}),
        skill: SkillBook.fromJson((j['skill'] as Map?)?.cast<String, dynamic>() ?? {}),
      );
}
