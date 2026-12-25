import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/app_constants.dart';
import '../game/game_contract.dart';
import 'board_save.dart';
import 'burrow.dart';
import 'daily_progress.dart';
import 'friends.dart';
import 'missions.dart';
import 'save_models.dart';
import 'toss_bridge.dart';

/// 저장 데이터(shared_preferences에 JSON 한 덩어리). 어디서든 `SaveService.instance`.
/// 값이 바뀌면 `notifyListeners()`로 알리므로 `ListenableBuilder`로 화면을 갱신할 수 있다.
class SaveService extends ChangeNotifier {
  SaveService._();
  static final SaveService instance = SaveService._();

  static const _key = 'hello_marmot_save_v1';

  /// 지금 시각. 테스트에서 날짜를 정할 때만 바꾼다.
  static DateTime Function() now = DateTime.now;

  SharedPreferences? _prefs;
  SaveData data = SaveData();

  /// 방금 오늘의 마멋을 처음 깼으면 그 결과. 도장 화면이 [takeDailyClear]로 가져간다.
  DailyClear? _dailyClear;

  DailyClear? takeDailyClear() {
    final c = _dailyClear;
    _dailyClear = null;
    return c;
  }

  /// 방금 끝난 판에서 찍은 친구 발자국과 새로 다 한 할 일. 결과 창이 보여 준다.
  FriendStep? lastFriendStep;
  List<Mission> lastMissions = const [];

  GameSettings get settings => data.settings;

  /// 저장 데이터를 읽는다(로딩 작업 1번). 깨진 데이터는 새로 시작한다.
  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    await BoardSave.instance.load();
    final raw = _prefs!.getString(_key);
    if (raw != null) {
      try {
        data = SaveData.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {
        data = SaveData();
      }
    }
    notifyListeners();
  }

  Future<void> _commit() async {
    notifyListeners();
    _prefs ??= await SharedPreferences.getInstance();
    final raw = jsonEncode(data.toJson());
    TossBridge.save(_key, raw);
    await _prefs!.setString(_key, raw);
  }

  Future<void> updateSettings(GameSettings s) {
    data.settings = s;
    return _commit();
  }

  Future<void> setPlayerName(String name) {
    final trimmed = name.trim();
    if (trimmed.isNotEmpty) data.playerName = trimmed;
    return _commit();
  }

  Future<void> setTutorialDone(bool done) {
    data.tutorialDone = done;
    return _commit();
  }

  /// 데이터 초기화(설정까지 모두).
  Future<void> reset() async {
    data = SaveData();
    _dailyClear = null;
    _appliedEarly = null;
    lastFriendStep = null;
    lastMissions = const [];
    await BoardSave.instance.clear();
    return _commit();
  }

  /// 오늘의 마멋에서 소개를 마친 것을 적어 둔다.
  Future<void> markDailySeen(String what) {
    data.daily.seen.add(what);
    return _commit();
  }

  /// 오늘 할 일을 날짜에 맞춘다(날이 바뀌었으면 새로 뽑는다).
  bool _rollMissions() =>
      data.missions.roll(now(), dailyOpen: data.dailyUnlocked, endlessOpen: data.endlessUnlocked);

  /// 로비를 보일 때 부른다. 새로 뽑았을 때만 저장한다.
  Future<void> refreshMissions() async {
    if (_rollMissions()) await _commit();
  }

  /// 다 한 일의 별을 받는다. 받은 별 수.
  Future<int> claimMission(Mission m) async {
    if (!m.ready || !data.missions.missions.contains(m)) return 0;
    m.claimed = true;
    data.bonus.total += MissionBoard.starsEach;
    await _commit();
    return MissionBoard.starsEach;
  }

  /// 셋을 다 한 선물 상자를 연다. 받은 별 수.
  Future<int> claimChest() async {
    if (!data.missions.chestReady) return 0;
    data.missions.chestClaimed = true;
    data.bonus.total += MissionBoard.chestStars;
    await _commit();
    return MissionBoard.chestStars;
  }

  /// 로비에 함께 설 친구를 정한다(null이면 기본 마멋).
  Future<void> setBuddy(MarmotFriend? f) {
    if (f == null || data.friends.met.contains(f)) data.friends.buddy = f;
    return _commit();
  }

  /// 별을 내고 만난 친구에게 간식을 대접한다. 못 만난 친구이거나 별이 모자라면 null.
  Future<TreatResult?> treatFriend(MarmotFriend f) async {
    if (!data.friends.met.contains(f) || data.spendableStars < FriendBook.treatCost) return null;
    final r = data.friends.treat(f);
    await _commit();
    return r;
  }

  /// 이 판으로 찍을 발자국: 처음 깨거나 별을 늘리면 1, 하트를 다 지켰으면 하나 더.
  /// 이미 별 셋인 스테이지와 오늘 깬 오늘의 마멋을 다시 하는 것은 세지 않는다.
  int _friendSteps(GameOutcome o) {
    if (!o.cleared) return 0;
    final fresh = switch (o.launch) {
      StageLaunch(:final stage) => o.stars > (data.stageStars[stage] ?? 0),
      DailyLaunch(:final date) => !data.daily.isDone(date),
      EndlessLaunch() => true,
      TutorialLaunch() => false,
    };
    return fresh ? (o.stars >= 3 ? 2 : 1) : 0;
  }

  /// 가구를 별(도장 전용 가구는 도장)로 사서 바로 놓는다. 이미 있거나 값이 모자라면 아무 일도 없이 false.
  Future<bool> buyBurrowItem(BurrowItem i) async {
    if (data.burrow.has(i) || !data.burrow.isOpen(i.slot.room) || data.shortFor(i) > 0) return false;
    data.burrow.owned.add(i.id);
    data.burrow.placed[i.slot.name] = i.id;
    await _commit();
    return true;
  }

  /// 별을 내고 새 방을 파낸다. 앞 방을 다 채우지 않았거나 별이 모자라면 false.
  Future<bool> openBurrowRoom(BurrowRoom r) async {
    if (!data.burrow.canDig(r) || data.spendableStars < r.cost) return false;
    data.burrow.rooms.add(r.name);
    await _commit();
    return true;
  }

  /// 이 판을 깨면 새로 받을 굴 꾸미기 별(무한 모드 하루 3개까지, 오늘의 마멋은 도장·연속·이번 달 선물).
  int bonusFor(GameLaunch launch) => switch (launch) {
    EndlessLaunch() => data.bonus.endlessLeft(now()) > 0 ? 1 : 0,
    DailyLaunch(:final date) => data.daily.giftIfCleared(date).total,
    _ => 0,
  };

  static String? _startKey(GameLaunch l) => switch (l) {
    StageLaunch(:final stage) => '$stage',
    DailyLaunch(:final date) => DailyProgress.keyOf(date),
    _ => null,
  };

  /// 아직 못 깬 판을 처음부터 시작했다. 두 번째부터는 "한 번에 깸"이 아니다.
  Future<void> markStart(GameLaunch l) async {
    final key = _startKey(l);
    final done = switch (l) {
      StageLaunch(:final stage) => data.stageStars.containsKey(stage),
      DailyLaunch(:final date) => data.daily.isDone(date),
      _ => true,
    };
    if (key == null || done) return;
    // 지난 날의 오늘의 마멋은 지운다.
    if (l is DailyLaunch) data.skill.starts.removeWhere((k, _) => k.contains('-') && k != key);
    data.skill.starts[key] = (data.skill.starts[key] ?? 0) + 1;
    await _commit();
  }

  /// 이 판을 깨면 받을 추가 별. 결과를 저장하기 전에 부른다.
  /// 스테이지는 힌트 없이 별이 판마다 한 번(이미 깬 판도 다시 해서 받을 수 있다), 한 번에 별은 처음 깰 때만.
  /// 오늘의 마멋은 그날 처음 깰 때, 무한 모드는 굴 별을 받는 하루 세 판까지.
  SkillStars skillFor(GameLaunch l, {bool hinted = false, bool revived = false}) {
    final once = !revived && (data.skill.starts[_startKey(l)] ?? 1) <= 1;
    return switch (l) {
      StageLaunch(:final stage) => SkillStars(
        noHint: !hinted && !data.skill.noHint.contains(stage),
        firstTry: once && !data.stageStars.containsKey(stage),
      ),
      DailyLaunch(:final date) when !data.daily.isDone(date) => SkillStars(noHint: !hinted, firstTry: once),
      EndlessLaunch() when data.bonus.endlessLeft(now()) > 0 => SkillStars(noHint: !hinted, firstTry: once),
      _ => const SkillStars(),
    };
  }

  /// 가진 가구로 바꿔 놓는다.
  Future<void> placeBurrowItem(BurrowItem i) async {
    if (!data.burrow.has(i) || data.burrow.at(i.slot) == i) return;
    data.burrow.placed[i.slot.name] = i.id;
    await _commit();
  }

  /// 결과 창을 띄우기 전에 미리 반영해 둔 판. 화면이 닫히며 같은 결과가 한 번 더 오면 건너뛴다.
  GameLaunch? _appliedEarly;

  /// 판을 깬 순간 바로 저장한다(결과 창에서 앱을 꺼도 기록이 남게).
  Future<void> applyClearedEarly(GameOutcome o, {SkillStars skill = const SkillStars()}) async {
    if (!o.cleared || o.launch is TutorialLaunch) return;
    await applyOutcome(o, skill: skill);
    _appliedEarly = o.launch;
  }

  /// 게임 화면이 돌려준 결과를 진행·별·점수·기록·도감·경험치에 반영한다.
  Future<void> applyOutcome(GameOutcome o, {SkillStars skill = const SkillStars()}) {
    final launch = o.launch;
    final early = _appliedEarly;
    _appliedEarly = null;
    if (o.cleared && identical(early, launch)) return Future.value();
    if (launch is TutorialLaunch) {
      if (o.cleared && launch.step >= AppConstants.tutorialSteps) {
        data.tutorialDone = true;
      }
      return _commit();
    }

    // 한 칸도 열지 않고 나간 판은 실패로 남기지 않는다.
    if (!o.cleared && o.seconds == 0 && o.score == 0 && o.fedMarmots.values.every((n) => n == 0)) return _commit();

    // 풀던 판을 남겨 두고 나왔으면 아직 진 것이 아니다.
    if (!o.cleared && BoardSave.instance.find(launch) != null) return _commit();

    _rollMissions();
    lastFriendStep = data.friends.walk(_friendSteps(o));
    lastMissions = data.missions.apply(o);

    if (o.cleared) {
      data.bonus.total += skill.count;
      if (launch is StageLaunch && skill.noHint) data.skill.noHint.add(launch.stage);
      data.skill.starts.remove(_startKey(launch));
    }

    String title;
    if (launch is StageLaunch) {
      title = '스테이지 ${launch.stage}';
      if (launch.stage > data.highestCleared) data.winStreak = o.cleared ? data.winStreak + 1 : 0;
      if (o.cleared) {
        final s = o.stars.clamp(1, 3);
        if (s > (data.stageStars[launch.stage] ?? 0)) {
          data.stageStars[launch.stage] = s;
        }
        if (o.score > (data.stageBest[launch.stage] ?? 0)) {
          data.stageBest[launch.stage] = o.score;
        }
      }
    } else if (launch is DailyLaunch) {
      title = '오늘의 마멋';
      if (o.cleared) {
        final c = data.daily.clear(launch.date, o.stars);
        data.bonus.total += c?.gift.total ?? 0;
        _dailyClear = c ?? _dailyClear;
      }
    } else if (launch is EndlessLaunch) {
      title = '무한 모드 ${launch.difficulty.label}';
      if (o.cleared) data.bonus.addEndless(now());
      if (o.cleared &&
          o.score > (data.endlessBest[launch.difficulty.name] ?? 0)) {
        data.endlessBest[launch.difficulty.name] = o.score;
      }
    } else {
      title = '판';
    }

    o.fedMarmots.forEach((w, n) {
      data.dex[w] = (data.dex[w] ?? 0) + n;
    });
    data.exp += SaveData.expFor(cleared: o.cleared, stars: o.stars);
    data.records.insert(
      0,
      PlayRecord(
        title: title,
        cleared: o.cleared,
        stars: o.cleared ? o.stars : 0,
        score: o.score,
        seconds: o.seconds,
        at: DateTime.now(),
      ),
    );
    if (data.records.length > AppConstants.maxRecords) {
      data.records.removeRange(AppConstants.maxRecords, data.records.length);
    }
    return _commit();
  }
}
