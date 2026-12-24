/// 마멋 굴 꾸미기: 꾸밀 자리 열 곳, 자리마다 가구 세 가지, 별로 치르는 값.
///
/// - 별은 스테이지와 오늘의 마멋에서 얻는다. 가구를 사도 지도와 로비에 보이는 모은 별은 줄지 않고,
///   "쓸 수 있는 별"만 줄어든다.
/// - 한 번 산 가구는 언제든 값없이 바꿔 놓을 수 있다.
/// - 값을 모두 더하면 300개(스테이지 100판의 별 전부)라 오늘의 마멋까지 하면 별 셋을 다 못 받아도 다 모을 수 있다.
library;

/// 꾸밀 자리. [x]·[y]는 390×480 방 그림에서 가구 가운데, [w]·[h]는 가구 그림 크기.
enum BurrowSlot {
  wall('벽', 195, 200, 390, 480),
  floor('바닥', 195, 400, 390, 480),
  bed('침대', 98, 324, 150, 104),
  table('식탁', 296, 334, 120, 96),
  rug('깔개', 196, 414, 214, 68),
  lamp('조명', 196, 76, 96, 112),
  window('창문', 104, 150, 104, 104),
  shelf('선반', 292, 184, 112, 92),
  frame('벽 장식', 196, 206, 70, 74),
  plant('화분', 200, 304, 66, 92);

  const BurrowSlot(this.label, this.x, this.y, this.w, this.h);
  final String label;
  final double x, y, w, h;

  /// 방 전체에 까는 자리(벽·바닥)인지.
  bool get isSurface => this == wall || this == floor;

  List<BurrowItem> get items => [
    for (final i in burrowItems)
      if (i.slot == this) i,
  ];
}

/// 가구 하나. [say]는 놓았을 때 마멋이 하는 말.
class BurrowItem {
  const BurrowItem(this.slot, this.no, this.name, this.price, this.say);
  final BurrowSlot slot;
  final int no;
  final String name;
  final int price;
  final String say;

  String get id => '${slot.name}_$no';
  String get asset => 'assets/images/burrow/$id.webp';
}

const burrowItems = <BurrowItem>[
  BurrowItem(BurrowSlot.wall, 1, '꽃무늬 벽지', 6, '벽에 꽃이 피었어요!'),
  BurrowItem(BurrowSlot.wall, 2, '통나무 벽', 11, '나무 냄새가 좋아요.'),
  BurrowItem(BurrowSlot.wall, 3, '별밤 벽지', 18, '별이 쏟아질 것 같아요!'),
  BurrowItem(BurrowSlot.floor, 1, '나무 마루', 6, '발바닥이 보송보송해요.'),
  BurrowItem(BurrowSlot.floor, 2, '체크 타일', 10, '칸을 세면서 걸어요!'),
  BurrowItem(BurrowSlot.floor, 3, '꽃잔디', 17, '굴 안이 풀밭이 됐어요!'),
  BurrowItem(BurrowSlot.bed, 1, '짚 둥지', 4, '폭 파묻히고 싶어요.'),
  BurrowItem(BurrowSlot.bed, 2, '통나무 침대', 9, '이불이 따뜻해요!'),
  BurrowItem(BurrowSlot.bed, 3, '구름 침대', 21, '둥실둥실 잠이 와요...'),
  BurrowItem(BurrowSlot.table, 1, '그루터기 식탁', 5, '도토리 드실래요?'),
  BurrowItem(BurrowSlot.table, 2, '둥근 찻상', 10, '따뜻한 차 한 잔 어때요?'),
  BurrowItem(BurrowSlot.table, 3, '쌀과자 잔칫상', 18, '오늘은 잔칫날이에요!'),
  BurrowItem(BurrowSlot.rug, 1, '나뭇잎 깔개', 4, '숲에서 주워 왔어요.'),
  BurrowItem(BurrowSlot.rug, 2, '줄무늬 깔개', 8, '데굴데굴 구르기 좋아요!'),
  BurrowItem(BurrowSlot.rug, 3, '무지개 깔개', 14, '무지개를 밟았어요!'),
  BurrowItem(BurrowSlot.lamp, 1, '등불', 5, '이제 안 무서워요!'),
  BurrowItem(BurrowSlot.lamp, 2, '버섯 등', 10, '은은하게 빛나요.'),
  BurrowItem(BurrowSlot.lamp, 3, '달 모빌', 17, '달님, 안녕?'),
  BurrowItem(BurrowSlot.window, 1, '풀밭 창문', 5, '바깥이 보여요!'),
  BurrowItem(BurrowSlot.window, 2, '눈 오는 창문', 9, '눈이 펑펑 와요!'),
  BurrowItem(BurrowSlot.window, 3, '무지개 창문', 16, '알록달록 예뻐요!'),
  BurrowItem(BurrowSlot.shelf, 1, '도토리 선반', 5, '간식이 가득해요!'),
  BurrowItem(BurrowSlot.shelf, 2, '그림책 선반', 9, '무슨 책부터 읽을까요?'),
  BurrowItem(BurrowSlot.shelf, 3, '꿀단지 찬장', 15, '달콤한 냄새가 나요!'),
  BurrowItem(BurrowSlot.frame, 1, '클로버 액자', 3, '행운이 올 거예요.'),
  BurrowItem(BurrowSlot.frame, 2, '가족사진', 8, '다 같이 찍었어요!'),
  BurrowItem(BurrowSlot.frame, 3, '뻐꾸기시계', 14, '뻐꾹! 간식 시간이에요.'),
  BurrowItem(BurrowSlot.plant, 1, '새싹 화분', 3, '무럭무럭 자라렴!'),
  BurrowItem(BurrowSlot.plant, 2, '해바라기 화분', 7, '꽃이 웃고 있어요!'),
  BurrowItem(BurrowSlot.plant, 3, '수정 화분', 13, '반짝반짝해요!'),
];

/// 저장되는 굴 상태.
class BurrowData {
  BurrowData({Set<String>? owned, Map<String, String>? placed}) : owned = owned ?? {}, placed = placed ?? {};

  /// 산 가구 [BurrowItem.id].
  final Set<String> owned;

  /// 자리 이름 → 지금 놓인 가구 id.
  final Map<String, String> placed;

  bool has(BurrowItem i) => owned.contains(i.id);

  BurrowItem? at(BurrowSlot s) {
    final id = placed[s.name];
    if (id == null) return null;
    for (final i in burrowItems) {
      if (i.slot == s && i.id == id) return i;
    }
    return null;
  }

  /// 지금까지 가구에 쓴 별. 값을 나중에 올리면 이미 산 사람의 별이 줄어드니 값은 내리기만 한다.
  int get spent => burrowItems.where(has).fold(0, (a, i) => a + i.price);

  int get count => burrowItems.where(has).length;
  bool get complete => count == burrowItems.length;

  /// 아직 없는 가구 가운데 가장 싼 것.
  BurrowItem? get cheapest {
    BurrowItem? best;
    for (final i in burrowItems) {
      if (!has(i) && (best == null || i.price < best.price)) best = i;
    }
    return best;
  }

  /// 가구를 이만큼 모으면 작은 마멋과 큰 마멋이 차례로 이사 온다.
  static const smallMovesInAt = 5;
  static const largeMovesInAt = 12;

  /// 굴에 사는 마멋 무게.
  List<int> get residents => [2, if (count >= smallMovesInAt) 1, if (count >= largeMovesInAt) 3];

  Map<String, dynamic> toJson() => {'owned': owned.toList(), 'placed': placed};

  factory BurrowData.fromJson(Map<String, dynamic> j) => BurrowData(
    owned: {for (final e in (j['owned'] as List?) ?? []) '$e'},
    placed: {for (final e in ((j['placed'] as Map?) ?? {}).entries) '${e.key}': '${e.value}'},
  );
}
