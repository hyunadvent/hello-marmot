import 'dart:math';

/// 스테이지를 깨면 찾아오는 마멋 친구. 그림은 `tools/art/friends_art.py`가 만든다(친구마다 네 장).
enum MarmotFriend {
  clover('네잎이', '행운을 나눠 주러 왔어요!'),
  straw('밀짚이', '오늘 밭일은 끝! 놀러 왔어요.'),
  scarf('포근이', '따뜻한 목도리, 같이 두를래요?'),
  berry('딸기', '달콤한 냄새가 나지 않아요?'),
  bee('붕붕이', '붕붕! 꽃길 따라 날아왔어요.'),
  chef('요리사', '갓 구운 쌀과자 드셔 보세요!'),
  painter('화가', '당신을 멋지게 그려 줄게요.'),
  sleepy('잠꾸러기', '하암... 여기서 자도 돼요?'),
  explorer('탐험가', '이 풀밭, 보물 냄새가 나는데요?'),
  wizard('마법사', '수리수리 마멋수리!'),
  astronaut('우주인', '달에도 쌀과자가 있을까요?'),
  king('임금님', '그대를 으뜸 마멋 지기로 임명하오!');

  const MarmotFriend(this.label, this.hello);
  final String label;

  /// 처음 만났을 때 하는 말.
  final String hello;

  /// 그림 네 장: 0 기본, 1 눈 깜빡, 2·3 손 흔들기.
  static const frames = 4;
  String frame(int i) => 'assets/images/friends/${name}_$i.webp';

  static MarmotFriend? byName(String? n) {
    for (final f in values) {
      if (f.name == n) return f;
    }
    return null;
  }
}

/// 판 하나를 깨며 새 친구 쪽으로 나아간 발자국.
class FriendStep {
  const FriendStep({required this.before, required this.after, required this.need, this.found});
  final int before;
  final int after;
  final int need;

  /// 발자국이 다 차 찾아온 친구.
  final MarmotFriend? found;
}

/// 만난 친구들과 다음 친구까지 모은 발자국.
class FriendBook {
  FriendBook({List<MarmotFriend>? met, this.steps = 0, this.buddy}) : met = met ?? [];

  /// 만난 차례대로.
  final List<MarmotFriend> met;
  int steps;

  /// 로비에 함께 서는 친구. 없으면 기본 마멋.
  MarmotFriend? buddy;

  bool get complete => met.length >= MarmotFriend.values.length;

  /// 다음 친구를 만나는 데 필요한 발자국: 첫 친구는 2, 그다음 3, 4, ... 최대 8.
  int get need => min(8, 2 + met.length);

  /// 발자국 [n]개를 찍는다. 다 차면 아직 못 만난 친구 가운데 앞쪽 셋 중 하나가 찾아온다.
  FriendStep? walk(int n, [Random? random]) {
    if (complete || n <= 0) return null;
    final before = steps, goal = need, after = min(goal, before + n);
    if (after < goal) {
      steps = after;
      return FriendStep(before: before, after: after, need: goal);
    }
    final near = MarmotFriend.values.where((f) => !met.contains(f)).take(3).toList();
    final f = near[(random ?? Random()).nextInt(near.length)];
    met.add(f);
    steps = 0;
    buddy ??= f;
    return FriendStep(before: before, after: goal, need: goal, found: f);
  }

  Map<String, dynamic> toJson() => {'met': [for (final f in met) f.name], 'steps': steps, 'buddy': buddy?.name};

  factory FriendBook.fromJson(Map<String, dynamic> j) {
    final met = <MarmotFriend>[];
    for (final n in (j['met'] as List? ?? [])) {
      final f = MarmotFriend.byName('$n');
      if (f != null && !met.contains(f)) met.add(f);
    }
    final buddy = MarmotFriend.byName(j['buddy'] as String?);
    return FriendBook(met: met, steps: j['steps'] as int? ?? 0, buddy: met.contains(buddy) ? buddy : null);
  }
}
