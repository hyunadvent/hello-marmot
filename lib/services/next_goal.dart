import 'dart:math';

import '../app/app_constants.dart';
import '../game/engine/engine.dart' show stageSpecs;
import '../game/game_contract.dart';
import 'save_models.dart';

/// 결과 화면에 보여 줄 다음 목표 하나. [before] → [value]만큼 막대가 차오른다([target]이 끝).
class NextGoal {
  const NextGoal(this.text, {required this.before, required this.value, required this.target});
  final String text;
  final int before;
  final int value;
  final int target;

  int get left => target - value;
  bool get reached => left <= 0;
}

const _poseGoals = [(10, '만세'), (30, '쿨쿨')];
const _sizeNames = {1: '작은', 2: '중간', 3: '큰'};

/// 방금 [launch]를 깬 뒤의 다음 목표. [d]는 이 판을 반영하기 전 기록이다.
/// 방금 이룬 것이 있으면 그것을, 아니면 가장 가까운 것을 고른다.
/// [bonus]는 이 판으로 받을 굴 꾸미기 별.
NextGoal? nextGoalAfter(
  SaveData d,
  GameLaunch launch, {
  required int stars,
  required Map<int, int> fed,
  int bonus = 0,
}) {
  final goals = <NextGoal>[];

  if (launch is StageLaunch && launch.stage > d.highestCleared) {
    final before = d.highestCleared, now = launch.stage;
    NextGoal stage(int target, int from, String done, String Function(int left) todo) => NextGoal(
      now >= target ? done : todo(target - now),
      before: max(0, before - from),
      value: now - from,
      target: target - from,
    );
    if (before < AppConstants.dailyUnlockStage) {
      goals.add(stage(AppConstants.dailyUnlockStage, 0, '로비에 오늘의 마멋이 열렸어요!', (n) => '$n판만 더 깨면 오늘의 마멋이 열려요'));
    } else if (before < AppConstants.endlessUnlockStage) {
      goals.add(stage(AppConstants.endlessUnlockStage, 0, '지도에 무한 모드가 열렸어요!', (n) => '$n판만 더 깨면 무한 모드가 열려요'));
    } else if (before < AppConstants.burrowUnlockStage) {
      goals.add(stage(AppConstants.burrowUnlockStage, 0, '로비에 마멋 굴이 열렸어요!', (n) => '$n판만 더 깨면 마멋 굴이 열려요'));
    }
    // 다음 구역: 첫 스테이지의 바로 앞 판을 깨면 열린다.
    var from = 0;
    for (final s in stageSpecs.where((s) => s.label.isNotEmpty)) {
      final target = s.stage - 1;
      if (target > before) {
        goals.add(stage(target, from, '새 구역 "${s.label}"에 도착했어요!', (n) => '$n판만 더 깨면 새 구역 "${s.label}"'));
        break;
      }
      from = target;
    }
    if (goals.isEmpty) {
      goals.add(stage(AppConstants.stageCount, from, '징검다리를 모두 건넜어요!', (n) => '징검다리 끝까지 $n판 남았어요'));
    }
  }

  // 굴에서 다음에 별을 쓸 곳(새 방 또는 가장 싼 가구). 이미 살 수 있으면 목표가 아니다.
  final next = d.burrow.goal;
  if (d.burrowUnlocked && next != null && d.spendableStars < next.price) {
    final int had = switch (launch) {
      StageLaunch(:final stage) => d.stageStars[stage] ?? 0,
      DailyLaunch(:final date) => d.daily.starsOn(date),
      _ => stars,
    };
    final int value = d.spendableStars + max<int>(0, stars - had) + bonus;
    // 이 판에서 별을 새로 얻었을 때만 보여 준다(막대가 멈춰 있지 않게).
    if (value > d.spendableStars) {
      final left = next.price - value;
      final room = next.room, item = next.item;
      goals.add(
        NextGoal(
          room != null
              ? (left <= 0 ? '굴에 ${room.label}을 파낼 별을 모았어요!' : '별 $left개 더 모으면 굴에 ${room.label}이 생겨요')
              : (left <= 0 ? '굴에 "${item!.name}" 놓을 별을 모았어요!' : '별 $left개 더 모으면 굴에 "${item!.name}"'),
          before: d.spendableStars,
          value: value,
          target: next.price,
        ),
      );
    }
  }

  // 도감의 새 모습.
  fed.forEach((w, n) {
    if (n <= 0) return;
    final had = d.dex[w] ?? 0;
    for (final (need, pose) in _poseGoals) {
      if (had >= need) continue;
      final name = '${_sizeNames[w]} 마멋 "$pose" 모습';
      goals.add(
        NextGoal(
          had + n >= need ? '도감에 $name이 생겼어요!' : '$name까지 ${need - had - n}마리',
          before: had,
          value: had + n,
          target: need,
        ),
      );
      break;
    }
  });

  // 레벨: 방금 올랐거나 거의 다 찼을 때, 또는 다른 목표가 없을 때.
  final into = d.exp % AppConstants.expPerLevel;
  final now = into + SaveData.expFor(cleared: true, stars: stars);
  final left = AppConstants.expPerLevel - now;
  if (goals.isEmpty || left <= AppConstants.expPerLevel ~/ 4) {
    final next = d.level + 1;
    goals.add(
      NextGoal(
        left <= 0 ? '레벨 $next 달성!' : '레벨 $next까지 경험치 $left',
        before: into,
        value: now,
        target: AppConstants.expPerLevel,
      ),
    );
  }

  final reached = goals.where((g) => g.reached);
  if (reached.isNotEmpty) return reached.first;
  // 남은 비율이 가장 작은 것. 같으면 앞(여는 것·새 구역)이 먼저.
  return goals.reduce((a, b) => b.left / b.target < a.left / a.target ? b : a);
}
