import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../game/game_contract.dart';
import 'daily_progress.dart';
import 'toss_bridge.dart';

/// 풀던 판을 저장해 두는 곳. 스테이지·오늘의 마멋·무한 모드마다 한 판씩만 남는다.
/// 한 수마다 저장하므로 진행 기록(SaveService)과 따로 둔다.
class BoardSave {
  BoardSave._();
  static final BoardSave instance = BoardSave._();

  static const _key = 'hello_marmot_board_v1';

  SharedPreferences? _prefs;
  Map<String, dynamic> _slots = {};

  /// 저장 자리와 그 자리에 든 판의 이름표. 튜토리얼은 저장하지 않는다.
  static (String, String)? _slotOf(GameLaunch l) => switch (l) {
    StageLaunch(:final stage) => ('stage', '$stage'),
    DailyLaunch(:final date) => ('daily', DailyProgress.keyOf(date)),
    EndlessLaunch(:final difficulty) => ('endless', difficulty.name),
    TutorialLaunch() => null,
  };

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    _slots = {};
    final raw = _prefs!.getString(_key);
    if (raw == null) return;
    try {
      _slots = (jsonDecode(raw) as Map).cast<String, dynamic>();
    } catch (_) {
      // 깨진 값은 버린다. 풀던 판만 사라지고 진행 기록은 그대로다.
    }
  }

  /// [launch]로 풀던 판(없으면 null). `seconds`는 그때까지 걸린 초, `hinted`는 힌트를 봤는지.
  ({Map<String, dynamic> game, int seconds, bool hinted})? find(GameLaunch launch) {
    final at = _slotOf(launch);
    if (at == null) return null;
    final s = _slots[at.$1];
    if (s is! Map || s['id'] != at.$2 || s['game'] is! Map) return null;
    return (
      game: (s['game'] as Map).cast<String, dynamic>(),
      seconds: (s['seconds'] as num?)?.toInt() ?? 0,
      hinted: s['hinted'] == true,
    );
  }

  /// 풀던 판을 남긴다. [game]이 null이면(끝난 판) 지운다.
  Future<void> put(GameLaunch launch, Map<String, dynamic>? game, int seconds, {bool hinted = false}) async {
    if (game == null) return remove(launch);
    final at = _slotOf(launch);
    if (at == null) return;
    _slots[at.$1] = {'id': at.$2, 'game': game, 'seconds': seconds, 'hinted': hinted};
    await _write();
  }

  Future<void> remove(GameLaunch launch) async {
    final at = _slotOf(launch);
    if (at == null || find(launch) == null) return;
    _slots.remove(at.$1);
    await _write();
  }

  Future<void> clear() async {
    _slots = {};
    await _write();
  }

  Future<void> _write() async {
    _prefs ??= await SharedPreferences.getInstance();
    final raw = jsonEncode(_slots);
    TossBridge.save(_key, raw);
    await _prefs!.setString(_key, raw);
  }
}
