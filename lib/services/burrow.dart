/// 마멋 굴 꾸미기: 방마다 꾸밀 자리, 자리마다 가구 세 가지(움직이는 가구가 더 있기도 하다), 별로 치르는 값.
///
/// - 별은 스테이지·오늘의 마멋·무한 모드에서 얻는다. 가구를 사거나 방을 파도 지도와 로비에 보이는
///   모은 별은 줄지 않고, "쓸 수 있는 별"만 줄어든다.
/// - 한 번 산 가구는 언제든 값없이 바꿔 놓을 수 있다.
/// - 움직이는 가구를 빼면 거실 가구 값의 합은 300개(스테이지 100판의 별 전부), 부엌은 여는 값까지 150개다.
///   꽃 마당은 다 채운 사람이 오래 모으는 방이라 움직이는 가구와 여는 값까지 608개로, 앞의 두 방을 더한 것과 같다.
///   움직이는 가구는 별을 오래 모아 들이는 특별한 가구라 같은 자리의 다른 가구보다 훨씬 비싸다.
/// - 도장 전용 가구([BurrowItem.stamps])는 오늘의 마멋 도장으로만 산다. 별 값·다음 목표·방 채우기에는 끼지 않는다.
library;

/// 굴의 방. 앞 방의 자리를 한 번씩 다 채우고 별 [cost]개를 내면 다음 방을 파낸다.
enum BurrowRoom {
  living('거실', 0),
  kitchen('부엌', 20),
  garden('꽃 마당', 40);

  const BurrowRoom(this.label, this.cost);
  final String label;

  /// 방을 파내는 값.
  final int cost;

  List<BurrowSlot> get slots => [
    for (final s in BurrowSlot.values)
      if (s.room == this) s,
  ];

  BurrowRoom? get previous => index == 0 ? null : values[index - 1];
  BurrowRoom? get next => index + 1 < values.length ? values[index + 1] : null;
}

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
  plant('화분', 200, 304, 66, 92),

  kwall('벽', 195, 200, 390, 480, BurrowRoom.kitchen),
  kfloor('바닥', 195, 400, 390, 480, BurrowRoom.kitchen),
  stove('화덕', 84, 266, 116, 206, BurrowRoom.kitchen),
  sink('개수대', 298, 310, 112, 116, BurrowRoom.kitchen),
  counter('조리대', 190, 316, 104, 104, BurrowRoom.kitchen),
  cupboard('그릇장', 292, 182, 112, 92, BurrowRoom.kitchen),
  tools('조리 도구', 182, 190, 96, 84, BurrowRoom.kitchen),
  garland('천장 걸이', 195, 64, 190, 74, BurrowRoom.kitchen),

  gwall('하늘', 195, 200, 390, 480, BurrowRoom.garden),
  gfloor('땅', 195, 400, 390, 480, BurrowRoom.garden),
  gsky('하늘 장식', 195, 92, 200, 96, BurrowRoom.garden),
  tree('나무', 78, 238, 132, 180, BurrowRoom.garden),
  fence('울타리', 195, 300, 352, 60, BurrowRoom.garden),
  pond('연못', 124, 368, 156, 76, BurrowRoom.garden),
  swing('쉼터', 292, 288, 136, 150, BurrowRoom.garden),
  gbed('꽃밭', 280, 396, 136, 62, BurrowRoom.garden);

  const BurrowSlot(this.label, this.x, this.y, this.w, this.h, [this.room = BurrowRoom.living]);
  final String label;
  final double x, y, w, h;
  final BurrowRoom room;

  bool get isWall => this == wall || this == kwall || this == gwall;
  bool get isFloor => this == floor || this == kfloor || this == gfloor;

  /// 방 전체에 까는 자리(벽·바닥, 마당은 하늘·땅)인지.
  bool get isSurface => isWall || isFloor;

  /// 천장에 매달리는 자리인지.
  bool get hangs => this == lamp || this == garland || this == gsky;

  List<BurrowItem> get items => [
    for (final i in burrowItems)
      if (i.slot == this) i,
  ];
}

/// 가구 하나. [say]는 놓았을 때 마멋이 하는 말.
class BurrowItem {
  const BurrowItem(this.slot, this.no, this.name, this.price, this.say, {this.moving = false, this.rise = 0})
    : stamps = 0,
      spread = 0;

  /// 도장으로만 살 수 있는 가구. 모두 움직인다.
  const BurrowItem.stamp(this.slot, this.no, this.name, this.stamps, this.say, {this.rise = 0, this.spread = 0})
    : price = 0,
      moving = true;

  final BurrowSlot slot;
  final int no;
  final String name;

  /// 별 값. 도장 전용 가구는 0.
  final int price;

  /// 도장 값. 별로 사는 가구는 0.
  final int stamps;
  final String say;

  bool get isStamp => stamps > 0;

  /// 놓으면 방 안에서 효과가 움직이는 특별한 가구인지.
  final bool moving;

  /// 자리보다 위로 더 솟은 높이(키가 큰 가구).
  final double rise;

  /// 자리보다 양옆으로 더 넓은 폭(한쪽).
  final double spread;

  String get id => '${slot.name}_$no';
  String get asset => 'assets/images/burrow/$id.webp';

  /// 상점 카드 그림. 도장 가구와 마당의 움직이는 가구는 움직이는 부분까지 겹친 완성 그림을 따로 쓴다.
  String get card => isStamp || (moving && slot.room == BurrowRoom.garden) ? 'assets/images/burrow/${id}_card.webp' : asset;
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
  BurrowItem(BurrowSlot.table, 4, '모닥불 벽난로', 40, '타닥타닥, 코코아 드실래요?', moving: true, rise: 40),
  BurrowItem(BurrowSlot.rug, 1, '나뭇잎 깔개', 4, '숲에서 주워 왔어요.'),
  BurrowItem(BurrowSlot.rug, 2, '줄무늬 깔개', 8, '데굴데굴 구르기 좋아요!'),
  BurrowItem(BurrowSlot.rug, 3, '무지개 깔개', 14, '무지개를 밟았어요!'),
  BurrowItem(BurrowSlot.lamp, 1, '등불', 5, '이제 안 무서워요!'),
  BurrowItem(BurrowSlot.lamp, 2, '버섯 등', 10, '은은하게 빛나요.'),
  BurrowItem(BurrowSlot.lamp, 3, '달 모빌', 17, '달님, 안녕?'),
  BurrowItem(BurrowSlot.lamp, 4, '반딧불 유리등', 22, '반딧불이 친구들이 왔어요!', moving: true),
  BurrowItem(BurrowSlot.window, 1, '풀밭 창문', 5, '바깥이 보여요!'),
  BurrowItem(BurrowSlot.window, 2, '눈 오는 창문', 9, '눈이 펑펑 와요!'),
  BurrowItem(BurrowSlot.window, 3, '무지개 창문', 16, '알록달록 예뻐요!'),
  BurrowItem(BurrowSlot.window, 4, '별똥별 창문', 28, '별똥별이다! 소원 빌어요!', moving: true),
  BurrowItem(BurrowSlot.shelf, 1, '도토리 선반', 5, '간식이 가득해요!'),
  BurrowItem(BurrowSlot.shelf, 2, '그림책 선반', 9, '무슨 책부터 읽을까요?'),
  BurrowItem(BurrowSlot.shelf, 3, '꿀단지 찬장', 15, '달콤한 냄새가 나요!'),
  BurrowItem(BurrowSlot.shelf, 4, '물방울 어항', 32, '물고기야, 안녕? 뻐끔뻐끔!', moving: true),
  BurrowItem(BurrowSlot.frame, 1, '클로버 액자', 3, '행운이 올 거예요.'),
  BurrowItem(BurrowSlot.frame, 2, '가족사진', 8, '다 같이 찍었어요!'),
  BurrowItem(BurrowSlot.frame, 3, '뻐꾸기시계', 14, '뻐꾹! 간식 시간이에요.'),
  BurrowItem(BurrowSlot.plant, 1, '새싹 화분', 3, '무럭무럭 자라렴!'),
  BurrowItem(BurrowSlot.plant, 2, '해바라기 화분', 7, '꽃이 웃고 있어요!'),
  BurrowItem(BurrowSlot.plant, 3, '수정 화분', 13, '반짝반짝해요!'),

  BurrowItem(BurrowSlot.kwall, 1, '체크 벽지', 3, '산뜻한 부엌이 됐어요!'),
  BurrowItem(BurrowSlot.kwall, 2, '꽃 타일 벽', 6, '반들반들 윤이 나요.'),
  BurrowItem(BurrowSlot.kwall, 3, '딸기밭 벽지', 10, '딸기를 따고 싶어요!'),
  BurrowItem(BurrowSlot.kfloor, 1, '둥근 돌바닥', 3, '시원해서 좋아요.'),
  BurrowItem(BurrowSlot.kfloor, 2, '엇갈린 마루', 6, '지그재그로 걸어요!'),
  BurrowItem(BurrowSlot.kfloor, 3, '꽃 타일 바닥', 10, '꽃을 밟고 춤춰요!'),
  BurrowItem(BurrowSlot.stove, 1, '흙 화덕', 4, '불을 지폈어요. 따뜻해요!'),
  BurrowItem(BurrowSlot.stove, 2, '벽돌 화덕', 7, '보글보글 끓고 있어요.'),
  BurrowItem(BurrowSlot.stove, 3, '무지개 오븐', 12, '케이크가 부풀어요!'),
  BurrowItem(BurrowSlot.stove, 4, '하트 무지개 오븐', 36, '김이 하트 모양이에요!', moving: true),
  BurrowItem(BurrowSlot.sink, 1, '나무 물통', 3, '물이 차가워요!'),
  BurrowItem(BurrowSlot.sink, 2, '돌 개수대', 6, '손부터 씻을게요.'),
  BurrowItem(BurrowSlot.sink, 3, '거품 개수대', 10, '비눗방울이 몽글몽글!'),
  BurrowItem(BurrowSlot.counter, 1, '그루터기 도마', 3, '송송 썰어 볼까요?'),
  BurrowItem(BurrowSlot.counter, 2, '반죽 조리대', 6, '조물조물 반죽해요.'),
  BurrowItem(BurrowSlot.counter, 3, '디저트 진열대', 9, '하나만 먹어도 돼요?'),
  BurrowItem(BurrowSlot.cupboard, 1, '접시 선반', 2, '접시가 반짝거려요.'),
  BurrowItem(BurrowSlot.cupboard, 2, '찻잔 그릇장', 5, '무슨 잔에 마실까요?'),
  BurrowItem(BurrowSlot.cupboard, 3, '별빛 그릇장', 8, '손님 오면 꺼낼래요!'),
  BurrowItem(BurrowSlot.tools, 1, '나무 국자 걸이', 2, '국자는 제 거예요!'),
  BurrowItem(BurrowSlot.tools, 2, '구리 냄비 걸이', 3, '댕댕 소리가 나요!'),
  BurrowItem(BurrowSlot.tools, 3, '앞치마 걸이', 5, '오늘은 누가 요리사?'),
  BurrowItem(BurrowSlot.garland, 1, '옥수수 줄', 1, '겨울 간식 준비 끝!'),
  BurrowItem(BurrowSlot.garland, 2, '말린 꽃다발', 2, '향기가 솔솔 나요.'),
  BurrowItem(BurrowSlot.garland, 3, '별 등 줄', 4, '부엌에 별이 떴어요!'),

  BurrowItem(BurrowSlot.gwall, 1, '뭉게구름 하늘', 10, '풍차가 보여요! 날씨 좋다!'),
  BurrowItem(BurrowSlot.gwall, 2, '노을 언덕', 18, '하늘이 귤색이에요.'),
  BurrowItem(BurrowSlot.gwall, 3, '벚꽃 동산', 28, '온 동산이 분홍이에요!'),
  BurrowItem(BurrowSlot.gfloor, 1, '클로버 잔디', 10, '네 잎 클로버를 찾아봐요!'),
  BurrowItem(BurrowSlot.gfloor, 2, '징검돌 꽃길', 18, '폴짝폴짝 건너요!'),
  BurrowItem(BurrowSlot.gfloor, 3, '튤립 들판', 28, '꽃 사이로 달려요!'),
  BurrowItem(BurrowSlot.gsky, 1, '알록달록 깃발', 8, '오늘은 마당 잔치예요!'),
  BurrowItem(BurrowSlot.gsky, 2, '꼬리 연', 14, '더 높이 날아라!'),
  BurrowItem(BurrowSlot.gsky, 3, '큰 무지개', 22, '구름이 웃고 있어요!'),
  BurrowItem(BurrowSlot.gsky, 4, '구름 열기구', 36, '저기 봐요! 손을 흔들어요!', moving: true),
  BurrowItem(BurrowSlot.tree, 1, '사과나무', 12, '하나 따 드릴까요?'),
  BurrowItem(BurrowSlot.tree, 2, '단풍나무', 20, '낙엽이 바스락거려요.'),
  BurrowItem(BurrowSlot.tree, 3, '등불 버드나무', 30, '밤에도 환해요!'),
  BurrowItem(BurrowSlot.fence, 1, '통나무 울타리', 8, '제가 묶었어요. 튼튼하죠?'),
  BurrowItem(BurrowSlot.fence, 2, '하얀 울타리', 14, '화분도 걸었어요!'),
  BurrowItem(BurrowSlot.fence, 3, '장미 덩굴', 24, '장미 향기가 솔솔 나요.'),
  BurrowItem(BurrowSlot.pond, 1, '빗물 웅덩이', 10, '첨벙첨벙! 장화 신었어요.'),
  BurrowItem(BurrowSlot.pond, 2, '연꽃 연못', 18, '연꽃이 활짝 폈어요!'),
  BurrowItem(BurrowSlot.pond, 3, '돌다리 연못', 30, '오리가 놀러 왔어요!'),
  BurrowItem(BurrowSlot.pond, 4, '개구리 합창 연못', 42, '개굴개굴! 노래가 시작돼요!', moving: true),
  BurrowItem(BurrowSlot.swing, 1, '통나무 벤치', 9, '옆에 앉으세요!'),
  BurrowItem(BurrowSlot.swing, 2, '줄무늬 해먹', 17, '흔들흔들 졸려요...'),
  BurrowItem(BurrowSlot.swing, 3, '파라솔 의자', 26, '주스 한 잔 드릴까요?'),
  BurrowItem(BurrowSlot.swing, 4, '꽃 그네', 40, '병아리가 먼저 탔어요!', moving: true),
  BurrowItem(BurrowSlot.gbed, 1, '데이지 꽃밭', 7, '하얀 꽃이 방긋 웃어요.'),
  BurrowItem(BurrowSlot.gbed, 2, '당근 텃밭', 13, '쑥 뽑아 볼까요?'),
  BurrowItem(BurrowSlot.gbed, 3, '장미 꽃밭', 22, '가시를 조심하세요!'),
  BurrowItem(BurrowSlot.gbed, 4, '나비 튤립밭', 34, '나비야, 여기 앉아!', moving: true),

  BurrowItem.stamp(BurrowSlot.frame, 4, '보석 나비 액자', 5, '나비가 액자에서 나왔어요!', rise: 18, spread: 5),
  BurrowItem.stamp(BurrowSlot.plant, 4, '황금 벚꽃 나무', 10, '꽃비가 내려요!', rise: 14, spread: 14),
  BurrowItem.stamp(BurrowSlot.counter, 4, '초콜릿 분수', 15, '딸기를 퐁당 찍어 먹어요!', rise: 30),
  BurrowItem.stamp(BurrowSlot.bed, 4, '별빛 왕실 침대', 20, '오늘 밤은 제가 임금님이에요!', rise: 64),
];

/// 별로 사는 가구.
final starItems = List<BurrowItem>.unmodifiable(burrowItems.where((i) => !i.isStamp));

/// 도장으로 사는 가구(값이 싼 것부터).
final stampItems = List<BurrowItem>.unmodifiable(
  burrowItems.where((i) => i.isStamp).toList()..sort((a, b) => a.stamps.compareTo(b.stamps)),
);

/// 굴에서 다음에 별을 쓸 곳: 새 방([room]) 또는 가구([item]).
class BurrowGoal {
  const BurrowGoal.room(BurrowRoom this.room) : item = null;
  const BurrowGoal.item(BurrowItem this.item) : room = null;
  final BurrowRoom? room;
  final BurrowItem? item;

  int get price => room?.cost ?? item!.price;
}

/// 저장되는 굴 상태.
class BurrowData {
  BurrowData({Set<String>? owned, Map<String, String>? placed, Set<String>? rooms})
    : owned = owned ?? {},
      placed = placed ?? {},
      rooms = rooms ?? {};

  /// 산 가구 [BurrowItem.id].
  final Set<String> owned;

  /// 자리 이름 → 지금 놓인 가구 id.
  final Map<String, String> placed;

  /// 파낸 방 이름. 거실은 처음부터 열려 있어 적지 않는다.
  final Set<String> rooms;

  bool has(BurrowItem i) => owned.contains(i.id);

  BurrowItem? at(BurrowSlot s) {
    final id = placed[s.name];
    if (id == null) return null;
    for (final i in burrowItems) {
      if (i.slot == s && i.id == id) return i;
    }
    return null;
  }

  // ---- 방 ----

  bool isOpen(BurrowRoom r) => r.cost == 0 || rooms.contains(r.name);
  List<BurrowRoom> get openRooms => [
    for (final r in BurrowRoom.values)
      if (isOpen(r)) r,
  ];

  /// 그 방에서 별로 모으는 가구의 수.
  static int totalIn(BurrowRoom r) => starItems.where((i) => i.slot.room == r).length;

  /// 가구를 하나라도 들인 자리 수.
  int filled(BurrowRoom r) => r.slots.where((s) => s.items.any(has)).length;

  /// 앞 방을 다 채워 벽에 금이 갔고, 별만 내면 파낼 수 있는지.
  bool canDig(BurrowRoom r) {
    final p = r.previous;
    return p != null && !isOpen(r) && isOpen(p) && filled(p) == p.slots.length;
  }

  /// 다음에 파낼 방(모두 열었으면 null).
  BurrowRoom? get nextRoom {
    for (final r in BurrowRoom.values) {
      if (!isOpen(r)) return r;
    }
    return null;
  }

  // ---- 별 ----

  /// 지금까지 굴에 쓴 별. 값을 나중에 올리면 이미 산 사람의 별이 줄어드니 값은 내리기만 한다.
  int get spent => burrowItems.where(has).fold(0, (a, i) => a + i.price) + openRooms.fold(0, (a, r) => a + r.cost);

  /// 들인 가구의 수(도장 가구 포함). 식구가 이사 오는 때를 정한다.
  int get count => burrowItems.where(has).length;
  int countIn(BurrowRoom r) => burrowItems.where((i) => i.slot.room == r && has(i)).length;

  /// 별로 모은 가구의 수. [totalIn]과 견주어 방을 다 채웠는지 본다(도장 가구는 없어도 된다).
  int collectedIn(BurrowRoom r) => starItems.where((i) => i.slot.room == r && has(i)).length;
  bool get complete => starItems.every(has);

  // ---- 도장 ----

  /// 도장 가구에 쓴 도장. 도장판의 도장 수는 줄지 않는다.
  int get stampsSpent => stampItems.where(has).fold(0, (a, i) => a + i.stamps);

  /// 다음에 살 도장 가구: 열린 방에서 아직 없는 것 가운데 가장 싼 것. 없으면 null.
  BurrowItem? get nextStampItem {
    for (final i in stampItems) {
      if (!has(i) && isOpen(i.slot.room)) return i;
    }
    return null;
  }

  /// 열린 방에서 아직 없는 별 가구 가운데 가장 싼 것.
  BurrowItem? get cheapest => cheapestIn(null);

  BurrowItem? cheapestIn(BurrowRoom? room) {
    BurrowItem? best;
    for (final i in starItems) {
      if (has(i) || !isOpen(i.slot.room) || (room != null && i.slot.room != room)) continue;
      if (best == null || i.price < best.price) best = i;
    }
    return best;
  }

  /// 다음에 별을 쓸 곳. 벽에 금이 간 방이 있으면 그 방이 먼저다.
  BurrowGoal? get goal {
    final r = nextRoom;
    if (r != null && canDig(r)) return BurrowGoal.room(r);
    final i = cheapest;
    return i == null ? null : BurrowGoal.item(i);
  }

  // ---- 식구 ----

  /// 가구를 이만큼 모으면 작은 마멋과 큰 마멋이 차례로 이사 온다.
  static const smallMovesInAt = 5;
  static const largeMovesInAt = 12;

  /// 부엌 가구를 이만큼 모으면 간식 냄새를 맡고 막내(작은 마멋)가 부엌에 온다.
  static const babyMovesInAt = 5;

  /// 마당 가구를 이만큼 모으면 꽃향기를 맡고 큰 마멋이 마당에 놀러 온다.
  static const guestMovesInAt = 5;

  /// [r]에 사는 마멋 무게. 맨 앞이 말을 하는 대표 마멋이다.
  /// 부엌이 열리면 중간 마멋이 요리사로 옮겨 가고, 거실은 작은 마멋과 큰 마멋이 지킨다.
  /// 마당에는 처음부터 꼬마 마멋이 나와 논다.
  List<int> residentsIn(BurrowRoom r) {
    final small = count >= smallMovesInAt, large = count >= largeMovesInAt;
    if (!isOpen(BurrowRoom.kitchen)) return r == BurrowRoom.living ? [2, if (small) 1, if (large) 3] : const [];
    return switch (r) {
      BurrowRoom.living => [1, if (large) 3],
      BurrowRoom.kitchen => [2, if (countIn(r) >= babyMovesInAt) 1],
      BurrowRoom.garden => isOpen(r) ? [1, if (countIn(r) >= guestMovesInAt) 3] : const [],
    };
  }

  /// 굴에 사는 마멋 수.
  int get population => openRooms.fold(0, (a, r) => a + residentsIn(r).length);

  Map<String, dynamic> toJson() => {'owned': owned.toList(), 'placed': placed, 'rooms': rooms.toList()};

  factory BurrowData.fromJson(Map<String, dynamic> j) => BurrowData(
    owned: {for (final e in (j['owned'] as List?) ?? []) '$e'},
    placed: {for (final e in ((j['placed'] as Map?) ?? {}).entries) '${e.key}': '${e.value}'},
    rooms: {for (final e in (j['rooms'] as List?) ?? []) '$e'},
  );
}
