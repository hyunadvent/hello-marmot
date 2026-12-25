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

  /// 간식 먹는 여섯 장: 받아 들기, 입으로, 와삭, 오물오물 둘, 꿀꺽.
  String eat(int i) => 'assets/images/friends/${name}_e$i.webp';

  /// 덩실 춤 세 장: 왼쪽, 가운데, 오른쪽.
  String dance(int i) => 'assets/images/friends/${name}_d$i.webp';

  /// 하트를 내미는 두 장.
  String heart(int i) => 'assets/images/friends/${name}_h$i.webp';

  /// [bond]만큼 친할 때 할 수 있는 말.
  List<String> talks(Bond bond) => _talks[this]!.sublist(0, bond.index);

  static MarmotFriend? byName(String? n) {
    for (final f in values) {
      if (f.name == n) return f;
    }
    return null;
  }
}

/// 친구와 친한 정도. 간식을 대접할수록 오르고, 오를 때마다 새 말과 몸짓을 보여 준다.
enum Bond {
  stranger('아직 서먹한 사이', 0),
  hello('얼굴을 아는 사이', 1),
  warm('반가운 사이', 3),
  close('친한 친구', 6),
  best('마음이 통하는 단짝', 10);

  const Bond(this.label, this.treats);
  final String label;

  /// 여기까지 대접한 간식 수.
  final int treats;

  Bond? get next => index + 1 < values.length ? values[index + 1] : null;

  static Bond of(int treats) => values.lastWhere((b) => treats >= b.treats);
}

/// 간식을 먹고 하는 말. 친해질 때마다 하나씩 늘어난다([Bond.hello]부터 차례로).
const _talks = {
  MarmotFriend.clover: [
    '고마워요! 오늘은 좋은 일이 생길 거예요.',
    '네잎클로버 찾는 법, 살짝 알려 줄까요?',
    '제일 큰 행운은 당신을 만난 거예요!',
    '이 클로버, 당신 주려고 아껴 뒀어요.',
  ],
  MarmotFriend.straw: [
    '일하고 먹는 간식이 제일 맛있어요!',
    '당근이 크면 하나 나눠 줄게요.',
    '우리 밭에 놀러 올래요?',
    '내년엔 당신 이름으로 꽃을 심을게요!',
  ],
  MarmotFriend.scarf: [
    '호호, 따뜻할 때 먹어야죠!',
    '코코아에 찍어 먹어도 맛있어요.',
    '추운 날엔 여기가 생각나요.',
    '다음엔 당신 목도리도 떠 올게요!',
  ],
  MarmotFriend.berry: [
    '냠! 딸기만큼 맛있어요.',
    '딸기잼을 발라 먹어 볼까요?',
    '제일 빨간 딸기는 당신 거예요.',
    '당신이랑 먹으면 뭐든 달콤해요!',
  ],
  MarmotFriend.bee: [
    '붕붕! 힘이 솟아요.',
    '꿀 한 방울 떨어뜨려 드릴까요?',
    '꽃길을 다 알려 줄게요, 따라와요!',
    '당신 주려고 꿀을 모으고 있어요!',
  ],
  MarmotFriend.chef: [
    '음, 굽기가 딱 좋은데요?',
    '비법은 천천히 굽는 거예요.',
    '신메뉴는 꼭 먼저 맛보여 줄게요.',
    '당신이 제 첫 번째 단골이에요!',
  ],
  MarmotFriend.painter: [
    '이 노릇한 색, 그리고 싶어요!',
    '당신 웃는 얼굴을 연습하고 있어요.',
    '굴 벽에 그림을 그려도 될까요?',
    '제 최고의 그림은 우리 둘이에요!',
  ],
  MarmotFriend.sleepy: [
    '냠... 꿈인가요?',
    '먹고 바로 자면... 행복해요.',
    '꿈에 당신이 나왔어요!',
    '제 별 인형, 하룻밤 빌려줄게요.',
  ],
  MarmotFriend.explorer: [
    '오, 이런 보물이 있었군요!',
    '지도에 이 굴을 표시해 뒀어요.',
    '다음 탐험은 같이 가요!',
    '제일 큰 보물은 여기 있었네요!',
  ],
  MarmotFriend.wizard: [
    '뿅! 과자가 사라졌어요.',
    '맛있어지는 주문을 걸었어요!',
    '비밀 마법을 하나 보여 줄게요.',
    '우리 우정은 마법도 못 풀어요!',
  ],
  MarmotFriend.astronaut: [
    '둥둥! 헬멧 안에서도 맛있어요.',
    '달에 가면 쌀과자를 심을래요.',
    '우주에서도 이 굴이 보여요!',
    '다음 로켓엔 당신 자리도 있어요!',
  ],
  MarmotFriend.king: [
    '음, 짐의 입에 꼭 맞도다!',
    '궁궐 간식보다 훌륭하오.',
    '그대에게만 왕관을 빌려주겠소.',
    '그대는 짐의 하나뿐인 벗이오!',
  ],
};

/// 판 하나를 깨며 새 친구 쪽으로 나아간 발자국.
class FriendStep {
  const FriendStep({required this.before, required this.after, required this.need, this.found});
  final int before;
  final int after;
  final int need;

  /// 발자국이 다 차 찾아온 친구.
  final MarmotFriend? found;
}

/// 간식 한 번을 대접한 결과.
class TreatResult {
  const TreatResult({required this.count, required this.levelUp, required this.say});

  /// 이 친구에게 지금까지 대접한 수(이번 것까지).
  final int count;

  /// 이번에 더 친해졌는지.
  final bool levelUp;
  final String say;

  Bond get bond => Bond.of(count);
}

/// 만난 친구들과 다음 친구까지 모은 발자국.
class FriendBook {
  FriendBook({List<MarmotFriend>? met, this.steps = 0, this.buddy, Map<MarmotFriend, int>? treats})
    : met = met ?? [],
      treats = treats ?? {};

  /// 간식 한 번의 값(별). 쓴 별은 횟수로 세므로, 값을 올리면 이미 대접한 사람의 별이 줄어든다.
  static const treatCost = 5;

  /// 만난 차례대로.
  final List<MarmotFriend> met;
  int steps;

  /// 로비에 함께 서는 친구. 없으면 기본 마멋.
  MarmotFriend? buddy;

  /// 친구마다 대접한 간식 수.
  final Map<MarmotFriend, int> treats;

  int treatsOf(MarmotFriend f) => treats[f] ?? 0;
  Bond bondOf(MarmotFriend f) => Bond.of(treatsOf(f));

  /// 간식에 쓴 별.
  int get spent => treats.values.fold(0, (a, n) => a + n) * treatCost;

  /// [f]에게 간식을 준다. 더 친해지면 그 단계의 새 말을, 아니면 아는 말을 차례로 한다.
  TreatResult treat(MarmotFriend f) {
    final before = bondOf(f), n = treatsOf(f) + 1;
    treats[f] = n;
    final bond = Bond.of(n), talks = f.talks(bond);
    return TreatResult(count: n, levelUp: bond != before, say: bond != before ? talks.last : talks[(n - bond.treats - 1) % talks.length]);
  }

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

  Map<String, dynamic> toJson() => {
    'met': [for (final f in met) f.name],
    'steps': steps,
    'buddy': buddy?.name,
    'treats': {for (final e in treats.entries) e.key.name: e.value},
  };

  factory FriendBook.fromJson(Map<String, dynamic> j) {
    final met = <MarmotFriend>[];
    for (final n in (j['met'] as List? ?? [])) {
      final f = MarmotFriend.byName('$n');
      if (f != null && !met.contains(f)) met.add(f);
    }
    final buddy = MarmotFriend.byName(j['buddy'] as String?);
    return FriendBook(
      met: met,
      steps: j['steps'] as int? ?? 0,
      buddy: met.contains(buddy) ? buddy : null,
      treats: {
        for (final e in (j['treats'] as Map? ?? const {}).entries)
          if (MarmotFriend.byName('${e.key}') case final f?) f: (e.value as num).toInt(),
      },
    );
  }
}
