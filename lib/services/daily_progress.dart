import 'dart:math';

/// 오늘의 마멋을 처음 깬 날 생긴 일(도장 화면이 축하할 때 쓴다).
class DailyClear {
  const DailyClear({required this.streak, required this.napsUsed, required this.gotNap, required this.milestone});

  /// 오늘까지 이어진 날 수.
  final int streak;

  /// 빠진 날을 지켜 준 낮잠권 수.
  final int napsUsed;

  /// 이번에 낮잠권을 새로 받았는지.
  final bool gotNap;

  /// 축하할 만한 날(3·7·14·30일, 그 뒤로 30일마다)인지.
  final bool milestone;
}

/// 오늘의 마멋 기록: 날짜별 별, 연속 기록, 낮잠권.
/// - 별 하나로 깨도 그날 도장이 찍히고 연속 기록이 이어진다.
/// - 하루 빠지면 낮잠권이 저절로 쓰여 기록을 지켜 준다(빠진 날 수만큼). 빠진 날은 연속 날 수에 넣지 않는다.
/// - 낮잠권은 한 장 갖고 시작하고, 7일을 이을 때마다 한 장씩 받아 [maxNaps]장까지 모은다.
class DailyProgress {
  DailyProgress({
    Map<String, int>? stars,
    Set<String>? napDays,
    Set<String>? seen,
    this.naps = 1,
    this.bestStreak = 0,
    int streak = 0,
    String? last,
  }) : stars = stars ?? {},
       napDays = napDays ?? {},
       seen = seen ?? {},
       _streak = streak,
       _last = last;

  static const maxNaps = 2;

  /// 날짜(`yyyy-MM-dd`) → 그날 받은 가장 많은 별.
  final Map<String, int> stars;

  /// 낮잠권이 지켜 준 날.
  final Set<String> napDays;

  /// 오늘의 마멋에서 이미 소개한 것(`2`·`3` 덩치, `hex` 육각형 판).
  final Set<String> seen;

  int naps;
  int bestStreak;
  int _streak;
  String? _last;

  static String keyOf(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static int _dayNo(DateTime d) => DateTime.utc(d.year, d.month, d.day).millisecondsSinceEpoch ~/ 86400000;

  bool isDone(DateTime day) => stars.containsKey(keyOf(day));
  int starsOn(DateTime day) => stars[keyOf(day)] ?? 0;
  bool isNap(DateTime day) => napDays.contains(keyOf(day));

  /// 마지막으로 깬 날과 [day] 사이에 빠진 날 수(이어서 했으면 0).
  int _missedBefore(DateTime day) {
    final l = _last == null ? null : DateTime.tryParse(_last!);
    return l == null ? 0 : max(0, _dayNo(day) - _dayNo(l) - 1);
  }

  /// [today]에 보여 줄 연속 날 수. 오늘 아직 안 했어도 낮잠권으로 지킬 수 있으면 살아 있다.
  int streakOn(DateTime today) => _missedBefore(today) <= naps ? _streak : 0;

  /// 오늘 깨면 쓰일 낮잠권 수(기록이 이미 끊겼으면 0).
  int napsNeeded(DateTime today) {
    final m = _missedBefore(today);
    return _streak > 0 && m <= naps ? m : 0;
  }

  /// [day] 판을 깼다. 그날 처음이면 결과를, 이미 도장을 받은 날이면 null.
  DailyClear? clear(DateTime day, int gotStars) {
    final key = keyOf(day);
    final s = gotStars.clamp(1, 3);
    final first = !stars.containsKey(key);
    stars[key] = max(s, stars[key] ?? 0);
    if (!first) return null;
    // 기기 날짜를 뒤로 돌린 경우: 별만 남기고 연속 기록은 건드리지 않는다.
    if (_last != null && key.compareTo(_last!) < 0) return null;

    final used = napsNeeded(day);
    if (_missedBefore(day) > naps) _streak = 0;
    for (var i = 1; i <= used; i++) {
      napDays.add(keyOf(DateTime(day.year, day.month, day.day - i)));
    }
    naps -= used;
    _streak++;
    _last = key;
    bestStreak = max(bestStreak, _streak);
    final got = _streak % 7 == 0 && naps < maxNaps;
    if (got) naps++;
    return DailyClear(
      streak: _streak,
      napsUsed: used,
      gotNap: got,
      milestone: const {3, 7, 14}.contains(_streak) || _streak % 30 == 0,
    );
  }

  Map<String, dynamic> toJson() => {
    'stars': stars,
    'napDays': napDays.toList(),
    'seen': seen.toList(),
    'naps': naps,
    'best': bestStreak,
    'streak': _streak,
    'last': _last,
  };

  factory DailyProgress.fromJson(Map<String, dynamic> j) => DailyProgress(
    stars: {for (final e in ((j['stars'] as Map?) ?? {}).entries) '${e.key}': (e.value as num).toInt()},
    napDays: {...((j['napDays'] as List?) ?? []).cast<String>()},
    seen: {...((j['seen'] as List?) ?? []).cast<String>()},
    naps: j['naps'] as int? ?? 1,
    bestStreak: j['best'] as int? ?? 0,
    streak: j['streak'] as int? ?? 0,
    last: j['last'] as String?,
  );
}
