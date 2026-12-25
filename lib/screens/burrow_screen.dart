import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../app/app_constants.dart';
import '../app/widgets/widgets.dart';
import '../art/art_assets.dart';
import '../art/marmot_sprite.dart';
import '../game/ui/speech_bubble.dart' show keepWords;
import '../services/audio_service.dart';
import '../services/burrow.dart';
import '../services/friends.dart';
import '../services/haptic_service.dart';
import '../services/save_models.dart';
import '../services/save_service.dart';
import 'burrow_dig.dart';
import 'burrow_effects.dart';
import 'burrow_fireflies.dart';
import 'burrow_marmot.dart';
import 'burrow_stamp.dart';
import 'friend_treat.dart';
import 'game_flow.dart';

const _roomW = 390.0, _roomH = 480.0;
const _img = 'assets/images/burrow';
const _green = Color(0xFF7FA040);

/// 로비의 마멋 굴 입구. 놓을 수 있는 가구가 있으면 알려 준다.
class BurrowBanner extends StatelessWidget {
  const BurrowBanner({super.key, required this.data, this.compact = false});
  final SaveData data;

  /// 낮은 화면에서 오늘의 마멋과 나란히 놓을 때.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final open = data.burrowUnlocked;
    final next = data.burrow.goal;
    final room = next?.room;
    final stars = data.spendableStars;
    final can = open && next != null && stars >= next.price;
    // 별로 살 것이 없을 때만 도장 가구를 알린다.
    final stamp = data.nextStampItem;
    final canStamp = open && !can && stamp != null && data.shortFor(stamp) == 0;
    // 살 것을 다 샀어도 친구에게 간식을 대접할 수 있다.
    final canTreat = next == null && data.friends.met.isNotEmpty && stars >= FriendBook.treatCost;
    // 두 입구를 나란히 놓는 낮은 화면에서는 읽히는 크기로 짧게 말한다.
    final short =
        !open
            ? '${AppConstants.burrowUnlockStage}판 깨면 열려요'
            : canStamp
            ? '도장 가구 가능!'
            : next == null
            ? (canTreat ? '간식 대접 가능!' : '다 모았어요!')
            : can
            ? (room != null ? '새 방 가능!' : '새 가구 가능!')
            : '별 ${next.price - stars}개 더!';
    final sub =
        compact
            ? short
            : !open
            ? '스테이지 ${AppConstants.burrowUnlockStage}를 깨면 열려요'
            : canStamp
            ? '도장 ${stamp.stamps}개로 특별한 가구를 놓아 보세요'
            : next == null
            ? (canTreat ? '친구에게 간식을 대접해 보세요' : '가구를 모두 모았어요!')
            : room != null
            ? (can ? '별 ${room.cost}개로 ${room.label}을 파낼 수 있어요!' : '별 ${room.cost - stars}개 더 모으면 ${room.label}!')
            : can
            ? '별 $stars개로 새 가구를 놓아 보세요'
            : '별 ${next.price - stars}개 더 모으면 새 가구!';
    return Semantics(
      button: open,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: open ? () => Navigator.of(context).push(fadeRoute(const BurrowScreen())) : null,
        child: WoodBox(
          radius: 20,
          rimWidth: 4,
          depth: 3,
          height: 58,
          fill: !open ? Wood.creamDeep : (can || canStamp ? const Color(0xFFFBE3A4) : const Color(0xFFEBD3B4)),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: [
              SizedBox(
                width: 38,
                child: open ? Image.asset('assets/images/map/prop_burrow.webp') : Image.asset(Wood.lock, height: 26),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('마멋 굴', style: TextStyle(color: Wood.text, fontSize: 18, height: 1.15)),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(sub, style: const TextStyle(color: Wood.textSub, fontSize: 14, height: 1.2)),
                    ),
                  ],
                ),
              ),
              if (open && !compact) const Icon(Icons.chevron_right_rounded, color: Wood.text, size: 28),
            ],
          ),
        ),
      ),
    );
  }
}

/// 마멋 굴: 모은 별로 가구를 놓아 꾸민다. 사기 전에 방에 미리 놓아 볼 수 있다.
class BurrowScreen extends StatefulWidget {
  const BurrowScreen({super.key});

  @override
  State<BurrowScreen> createState() => _BurrowScreenState();
}

class _BurrowScreenState extends State<BurrowScreen> {
  SaveService get _save => SaveService.instance;

  /// 지금 보고 있는 방.
  BurrowRoom _room = BurrowRoom.living;
  final _pages = PageController();
  late BurrowSlot _slot = _firstSlot();

  /// 아직 사지 않고 방에 대어 본 가구.
  BurrowItem? _preview;
  int _cheer = 0;

  /// 방금 놓은 가구(반짝이 연출)와 놓은 횟수.
  BurrowItem? _justPlaced;
  int _placedNo = 0;

  String? _say;
  Timer? _sayTimer;
  final _marmotX = ValueNotifier<double>(196);

  /// 요리사가 바닥에 내려놓은 간식 쟁반의 x.
  double? _snackX;
  double _lastSnackX = 250;
  ScrollController? _cardsCtl;
  BurrowSlot? _cardsOf;
  Timer? _snackTimer;
  final _chips = ScrollController();
  bool _busy = false;

  /// 처음 고른 자리: 빈 자리 가운데 가장 싼 가구가 있는 곳.
  BurrowSlot _firstSlot() {
    final next = _save.data.burrow.cheapestIn(_room);
    return next?.slot ?? (_room == BurrowRoom.living ? BurrowSlot.bed : _room.slots.first);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _showChip(jump: true);
      final b = _save.data.burrow;
      final dig = b.nextRoom;
      _speak(
        b.count == 0
            ? '여기가 제 굴이에요!\n꾸며 주실래요?'
            : dig != null && b.canDig(dig)
            ? '${dig.previous == _room ? '' : '${dig.previous!.label} '}벽에서 바스락 소리가 나요!'
            : '어서 와요!',
      );
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _readAhead(_room);
  }

  /// 그 방의 가구 그림을 미리 읽는다.
  void _readAhead(BurrowRoom r) {
    for (final i in burrowItems) {
      if (i.slot.room != r || i.slot.isSurface) continue;
      precacheImage(AssetImage(i.asset), context);
      // 효과 그림은 놓았거나 대어 볼 때만 읽는다(장수가 많다).
      if (_save.data.burrow.at(i.slot) == i) _readEffect(i);
    }
  }

  void _readEffect(BurrowItem i) {
    for (final f in ItemEffect.frames(i)) {
      precacheImage(AssetImage(f), context);
    }
  }

  @override
  void dispose() {
    _sayTimer?.cancel();
    _snackTimer?.cancel();
    _cardsCtl?.dispose();
    _pages.dispose();
    _marmotX.dispose();
    _chips.dispose();
    super.dispose();
  }

  void _speak(String text) {
    _sayTimer?.cancel();
    setState(() => _say = text);
    _sayTimer = Timer(const Duration(milliseconds: 2800), () {
      if (mounted) setState(() => _say = null);
    });
  }

  /// 고른 자리의 이름표가 보이게 민다.
  void _showChip({bool jump = false}) {
    if (!_chips.hasClients) return;
    final max = _chips.position.maxScrollExtent;
    final to = (max * _room.slots.indexOf(_slot) / (_room.slots.length - 1)).clamp(0.0, max);
    jump
        ? _chips.jumpTo(to)
        : _chips.animateTo(to, duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic);
  }

  void _select(BurrowSlot s) {
    AudioService.instance.playSfx(Sfx.button);
    if (s == _slot) return;
    setState(() {
      _slot = s;
      _preview = null;
    });
    _showChip();
  }

  // ---- 방 옮기기 ----

  void _goRoom(BurrowRoom r) {
    AudioService.instance.playSfx(Sfx.button);
    _pages.animateToPage(r.index, duration: const Duration(milliseconds: 420), curve: Curves.easeInOutCubic);
  }

  void _enter(int page) {
    final r = BurrowRoom.values[page];
    if (r == _room) return;
    _sayTimer?.cancel();
    _snackTimer?.cancel();
    setState(() {
      _room = r;
      _slot = _firstSlot();
      _preview = _justPlaced = null;
      _say = null;
      _snackX = null;
      _marmotX.value = _startX(r, 0);
    });
    _readAhead(r);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _showChip(jump: true);
    });
  }

  /// 간식 쟁반이 바닥에 놓였다. 다 먹을 만큼 두었다가 치운다.
  void _serve(double x) {
    _snackTimer?.cancel();
    setState(() => _snackX = _lastSnackX = x);
    _snackTimer = Timer(const Duration(seconds: 13), () {
      if (mounted) setState(() => _snackX = null);
    });
  }

  /// 금이 간 벽을 눌렀다: 별을 내고 마멋이 새 방을 파낸다.
  Future<void> _askDig(BurrowRoom r) async {
    if (_busy) return;
    _busy = true;
    try {
      AudioService.instance.playSfx(Sfx.button);
      final left = r.cost - _save.data.spendableStars;
      final ok = await showMarmotPopup<bool>(
        context,
        title: '벽에 금이 갔어요!',
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const MarmotSprite(pose: MarmotPose.alarmed, height: 104),
            const SizedBox(height: 10),
            Text(
              '${r == BurrowRoom.garden ? '벽 틈으로 햇빛이 새어 들어와요.' : '벽 너머에 빈 곳이 있나 봐요.'}\n'
              '마멋이 파내면 ${r.label}이 생겨요!',
              style: const TextStyle(color: Wood.text, fontSize: 17, height: 1.4),
            ),
          ],
        ),
        actions:
            (ctx) => [
              PrimaryButton(
                label: left <= 0 ? '별 ${r.cost}개로 파내기' : '별 $left개가 더 필요해요',
                icon: left <= 0 ? Icons.star_rounded : null,
                height: 52,
                fontSize: 20,
                onPressed: left <= 0 ? () => Navigator.pop(ctx, true) : null,
              ),
              SecondaryButton(label: '나중에', green: false, onPressed: () => Navigator.pop(ctx, false)),
            ],
      );
      if (ok != true || !mounted) return;
      if (!await _save.openBurrowRoom(r) || !mounted) return;
      _readAhead(r);
      await Navigator.of(context).push(fadeRoute<void>(BurrowDigScreen(room: r)));
      if (!mounted) return;
      _pages.jumpToPage(r.index);
      setState(() => _cheer++);
      _speak('여기가 ${r.label}이에요! ${r == BurrowRoom.garden ? '꽃을 잔뜩 심어요.' : '맛있는 걸 구워 줄게요.'}');
    } finally {
      _busy = false;
    }
  }

  Future<void> _treat() async {
    if (_busy) return;
    _busy = true;
    try {
      AudioService.instance.playSfx(Sfx.button);
      await showFriendTreat(context);
    } finally {
      _busy = false;
    }
  }

  /// 도장 수를 눌렀다: 다음에 살 도장 가구를 방에 대어 보여 준다.
  Future<void> _showStampItem() async {
    AudioService.instance.playSfx(Sfx.button);
    final i = _save.data.nextStampItem;
    if (i == null) {
      final all = stampItems.every(_save.data.burrow.has);
      _speak(all ? '도장 가구를 다 모았어요!' : '새 방을 열면 도장 가구가 더 있어요!');
      return;
    }
    if (i.slot.room != _room) {
      await _pages.animateToPage(
        i.slot.room.index,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeInOutCubic,
      );
      if (!mounted) return;
    }
    _readEffect(i);
    setState(() {
      _slot = i.slot;
      _preview = i;
      _say = null;
    });
    _showChip();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _revealCard(i);
    });
  }

  /// 옆에 걸친 카드를 다 보이게 민다.
  void _revealCard(BurrowItem i) {
    if (_cardsOf != i.slot || !(_cardsCtl?.hasClients ?? false)) return;
    unawaited(
      _cardsCtl!.animateTo(
        i.no > 2 ? _cardsCtl!.position.maxScrollExtent : 0,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  void _celebrate(BurrowItem i) {
    setState(() {
      _preview = null;
      _justPlaced = i;
      _placedNo++;
      _cheer++;
    });
    _speak(i.say);
  }

  Future<void> _tapItem(BurrowItem i) async {
    _readEffect(i);
    _revealCard(i);
    final b = _save.data.burrow;
    if (!b.has(i)) {
      AudioService.instance.playSfx(Sfx.pickup);
      setState(() {
        _preview = _preview == i ? null : i;
        _say = null; // 대어 본 가구를 말풍선이 가리지 않게
      });
      return;
    }
    if (b.at(i.slot) == i) {
      AudioService.instance.playSfx(Sfx.button);
      setState(() => _preview = null);
      return;
    }
    AudioService.instance.playSfx(Sfx.place);
    HapticService.instance.light();
    await _save.placeBurrowItem(i);
    if (mounted) _celebrate(i);
  }

  Future<void> _buy(BurrowItem i) async {
    if (_busy) return;
    _busy = true;
    try {
      final b = _save.data.burrow;
      final before = {for (final r in b.openRooms) r: b.residentsIn(r).length};
      final dig = b.nextRoom;
      final cracked = dig != null && b.canDig(dig);
      final full = b.collectedIn(_room) == BurrowData.totalIn(_room);
      if (!await _save.buyBurrowItem(i) || !mounted) return;
      AudioService.instance.playSfx(Sfx.star);
      HapticService.instance.light();
      _celebrate(i);
      final (room, weight) =
          [
            for (final r in b.openRooms)
              if (b.residentsIn(r).length > before[r]!) (r, b.residentsIn(r).last),
          ].firstOrNull ??
          (null, 0);
      final done = !full && b.collectedIn(_room) == BurrowData.totalIn(_room);
      final crack = !cracked && dig != null && b.canDig(dig);
      if (room == null && !done && !crack) return;
      await Future<void>.delayed(const Duration(milliseconds: 1300));
      if (!mounted) return;
      if (room != null || done) AudioService.instance.playSfx(Sfx.win);
      if (room != null) {
        await _party(
          title: '새 식구가 왔어요!',
          size: MarmotSize.fromWeight(weight),
          text: switch ((room, weight)) {
            (BurrowRoom.kitchen, _) => '고소한 냄새를 맡고\n막내 마멋이 부엌에 왔어요.',
            (BurrowRoom.garden, _) => '꽃향기를 따라\n큰 마멋이 마당에 놀러 왔어요.',
            (_, 1) => '포근한 굴을 보고\n작은 마멋이 이사 왔어요.',
            _ => '살기 좋은 굴이라는 소문을 듣고\n큰 마멋도 이사 왔어요.',
          },
        );
      }
      if (done && mounted) {
        await _party(
          title: b.complete ? '굴 꾸미기 완성!' : '${_room.label} 꾸미기 완성!',
          size: MarmotSize.medium,
          text: '${_room.label} 가구 ${BurrowData.totalIn(_room)}가지를 모두 모았어요.\n이제 마음껏 바꿔 놓아 보세요!',
        );
      }
      if (crack && mounted) {
        AudioService.instance.playSfx(Sfx.heartLose);
        HapticService.instance.light();
        _speak('방금 벽에 금이 갔어요!');
      }
    } finally {
      _busy = false;
    }
  }

  Future<void> _party({required String title, required MarmotSize size, required String text}) => showMarmotPopup<void>(
    context,
    title: title,
    overlay: const Confetti(),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        MarmotSprite(size: size, pose: MarmotPose.victory, height: 120),
        const SizedBox(height: 10),
        Text(text, style: const TextStyle(color: Wood.text, fontSize: 17, height: 1.4)),
      ],
    ),
    actions: (ctx) => [PrimaryButton(label: '반가워요!', height: 52, fontSize: 20, onPressed: () => Navigator.pop(ctx))],
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFA67850),
      body: ListenableBuilder(
        listenable: _save,
        builder: (context, _) {
          final d = _save.data;
          return Stack(
            children: [
              Positioned.fill(child: Image.asset('$_img/dirt.webp', fit: BoxFit.cover, alignment: Alignment.topCenter)),
              Column(
                children: [
                  _Top(title: d.burrow.openRooms.length > 1 ? _room.label : '마멋 굴', stars: d.spendableStars),
                  Expanded(
                    child: Stack(
                      children: [
                        PageView(
                          controller: _pages,
                          onPageChanged: _enter,
                          children: [
                            for (final r in d.burrow.openRooms)
                              Center(
                                key: ValueKey(r),
                                child: FittedBox(
                                  child: SizedBox(width: _roomW, height: _roomH, child: _roomView(d.burrow, r)),
                                ),
                              ),
                          ],
                        ),
                        if (d.friends.met.isNotEmpty)
                          Positioned(left: 16, top: 0, child: TreatPill(onTap: () => unawaited(_treat()))),
                        Positioned(
                          right: 16,
                          top: 0,
                          child: StampPill(count: d.spendableStamps, onTap: () => unawaited(_showStampItem())),
                        ),
                      ],
                    ),
                  ),
                  _panel(d),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  // ---- 방 ----

  /// 방 그림에서 가구를 그리는 차례(뒤에 있는 것부터).
  static const _order = {
    BurrowRoom.living: [
      BurrowSlot.window,
      BurrowSlot.shelf,
      BurrowSlot.frame,
      BurrowSlot.lamp,
      BurrowSlot.rug,
      BurrowSlot.plant,
      BurrowSlot.bed,
      BurrowSlot.table,
    ],
    BurrowRoom.kitchen: [
      BurrowSlot.garland,
      BurrowSlot.cupboard,
      BurrowSlot.tools,
      BurrowSlot.counter,
      BurrowSlot.stove,
      BurrowSlot.sink,
    ],
    BurrowRoom.garden: [
      BurrowSlot.gsky,
      BurrowSlot.fence,
      BurrowSlot.tree,
      BurrowSlot.swing,
      BurrowSlot.pond,
      BurrowSlot.gbed,
    ],
  };

  /// 방에서 [no]번째 마멋이 처음 서는 자리.
  static double _startX(BurrowRoom r, int no) => switch (r) {
    BurrowRoom.living => const [196.0, 96.0, 300.0][no],
    BurrowRoom.kitchen => const [196.0, 92.0][no],
    BurrowRoom.garden => const [196.0, 300.0][no],
  };

  Widget _roomView(BurrowData b, BurrowRoom room) {
    final here = room == _room;
    final living = room == BurrowRoom.living, kitchen = room == BurrowRoom.kitchen;
    BurrowItem? shown(BurrowSlot s) => _preview?.slot == s ? _preview : b.at(s);
    final bed = living && b.at(BurrowSlot.bed) != null && _preview?.slot != BurrowSlot.bed;
    final residents = b.residentsIn(room);
    Widget surface(BurrowSlot s, double top, double height) => Positioned(
      left: 0,
      top: 0,
      width: _roomW,
      height: _roomH,
      child: Stack(
        children: [
          Positioned.fill(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 380),
              child: Image.asset(
                shown(s)?.asset ?? '$_img/${room == BurrowRoom.garden ? 'g' : ''}${s.isWall ? 'wall' : 'floor'}_0.webp',
                key: ValueKey(shown(s)?.id),
                width: _roomW,
                height: _roomH,
                fit: BoxFit.fill,
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: top,
            height: height,
            child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => _select(s)),
          ),
        ],
      ),
    );
    Widget item(BurrowSlot s) {
      final i = shown(s);
      final rise = i?.rise ?? 0, spread = i?.spread ?? 0;
      final effect = i == null ? null : ItemEffect.of(i);
      return Positioned(
        left: s.x - s.w / 2 - spread,
        top: s.y - s.h / 2 - rise,
        width: s.w + spread * 2,
        height: s.h + rise,
        child: GestureDetector(
          key: ValueKey('slot_${s.name}'),
          behavior: HitTestBehavior.opaque,
          onTap: () => _select(s),
          child:
              i == null
                  ? _EmptySpot(selected: s == _slot)
                  : _Pop(
                    key: ValueKey('${i.id}_${_justPlaced == i ? _placedNo : 0}'),
                    hanging: s.hangs,
                    child: Stack(
                      fit: StackFit.expand,
                      clipBehavior: Clip.none,
                      children: [
                        Image.asset(i.asset, fit: BoxFit.fill, filterQuality: FilterQuality.medium),
                        if (effect != null) effect,
                      ],
                    ),
                  ),
        ),
      );
    }

    final placed = _justPlaced;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        surface(room.slots.firstWhere((s) => s.isWall), 20, 298),
        surface(room.slots.firstWhere((s) => s.isFloor), 318, 146),
        Positioned.fill(child: IgnorePointer(child: Image.asset('$_img/rim.webp', fit: BoxFit.fill))),
        for (final s in _order[room]!) item(s),
        if (living && shown(BurrowSlot.lamp)?.id == 'lamp_4') const Positioned.fill(child: LampGlow()),
        if (room.previous case final prev?) _Tunnel(to: prev, left: true, onTap: () => _goRoom(prev)),
        if (room.next case final next?)
          if (b.isOpen(next))
            _Tunnel(to: next, onTap: () => _goRoom(next))
          else if (b.canDig(next))
            _Crack(room: next, onTap: () => _askDig(next)),
        // 큰 마멋이 맨 뒤, 작은 마멋이 맨 앞.
        for (final w in const [3, 2, 1])
          if (residents.contains(w))
            BurrowMarmot(
              key: ValueKey('m$w'),
              weight: w,
              startX: _startX(room, residents.indexOf(w)),
              floorY: const {3: 428.0, 2: 444.0, 1: 460.0}[w]!,
              cheer: _cheer,
              canSleep: bed && w == residents.first,
              bedY: b.at(BurrowSlot.bed)?.no == 1 ? 348 : 334, // 둥지는 폭 파묻힌다
              cook: kitchen && w == residents.first,
              hasStove: b.at(BurrowSlot.stove) != null,
              snackX: kitchen ? _snackX : null,
              onServe: _serve,
              onMoved:
                  w == residents.first
                      ? (x) {
                        if (room == _room) _marmotX.value = x;
                      }
                      : null,
              onTap: w == residents.first ? _greet : null,
            ),
        if (living && shown(BurrowSlot.lamp)?.id == 'lamp_4') const Positioned.fill(child: Fireflies()),
        if (kitchen)
          Positioned(
            left: (_snackX ?? _lastSnackX) - 32,
            top: 422,
            width: 64,
            height: 36,
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: _snackX == null ? 0 : 1,
                duration: Duration(milliseconds: _snackX == null ? 500 : 80),
                child: Image.asset('$_img/snack.webp', filterQuality: FilterQuality.medium),
              ),
            ),
          ),
        if (here && placed != null)
          Positioned(
            left: placed.slot.x - 100,
            top: (placed.slot.isFloor ? 400 : placed.slot.y) - 100,
            width: 200,
            height: 200,
            child: IgnorePointer(child: _Twinkle(key: ValueKey(_placedNo))),
          ),
        if (_preview case final p? when here)
          Positioned(
            left: 0,
            right: 0,
            // 방 가운데의 키 큰 가구는 가리지 않게 그 위에 띄운다.
            top:
                p.isStamp && p.slot.y > 262 && (p.slot.x - _roomW / 2).abs() < 40
                    ? min(262, p.slot.y - p.slot.h / 2 - p.rise - 34)
                    : 262,
            child: const IgnorePointer(child: Center(child: _PreviewTag())),
          ),
        if (_say case final say? when here)
          ValueListenableBuilder<double>(
            valueListenable: _marmotX,
            builder:
                (_, x, child) => AnimatedPositioned(
                  duration: const Duration(milliseconds: 110),
                  left: (x - 95).clamp(16.0, _roomW - 206),
                  width: 190,
                  bottom: _roomH - 362,
                  child: child!,
                ),
            child: IgnorePointer(child: Center(child: _Say(say, key: ValueKey(say)))),
          ),
      ],
    );
  }

  static const _greetings = ['간지러워요!', '같이 놀아요!', '쌀과자 먹고 싶어요.', '굴이 참 포근해요.', '헤헤, 안녕!', '오늘은 뭐 할까요?'];
  static const _gardenGreetings = ['꽃향기가 좋아요!', '같이 놀아요!', '햇볕이 따뜻해요.', '나비를 따라가 볼까요?', '헤헤, 안녕!', '바람이 살랑살랑 불어요.'];
  int _greetNo = 0;

  void _greet() {
    AudioService.instance.playSfx(Sfx.eat);
    HapticService.instance.light();
    final lines = _room == BurrowRoom.garden ? _gardenGreetings : _greetings;
    _speak(lines[_greetNo++ % lines.length]);
  }

  // ---- 아래 고르는 판 ----

  /// 카드 줄을 옆으로 미는 손잡이. 자리마다 새로 만들고, 놓은 가구가 보이는 곳에서 시작한다.
  ScrollController _cards(double start) {
    if (_cardsOf != _slot) {
      final old = _cardsCtl;
      WidgetsBinding.instance.addPostFrameCallback((_) => old?.dispose());
      _cardsOf = _slot;
      _cardsCtl = ScrollController(initialScrollOffset: max(0, start));
    }
    return _cardsCtl!;
  }

  Widget _panel(SaveData d) {
    final b = d.burrow;
    return Container(
      decoration: const BoxDecoration(
        color: Wood.cream,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(top: BorderSide(color: Wood.outline, width: 2)),
        boxShadow: [
          BoxShadow(color: Wood.outline, offset: Offset(0, -7)),
          BoxShadow(color: Wood.rim, offset: Offset(0, -5)),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(0, 10, 0, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: 36,
                child: SingleChildScrollView(
                  controller: _chips,
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      for (final s in _room.slots)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: _Chip(
                            label: s.label,
                            selected: s == _slot,
                            done: s.items.every((i) => i.isStamp || b.has(i)),
                            stamp: s.items.any((i) => i.isStamp && !b.has(i)),
                            onTap: () => _select(s),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              LayoutBuilder(
                builder: (context, box) {
                  final items = _slot.items;
                  // 네 가지가 넘으면 다음 카드가 살짝 보이게 좁혀 옆으로 민다.
                  final more = items.length > 3;
                  final w = (box.maxWidth - (more ? 12 : 24)) / (more ? 3.4 : 3);
                  final at = items.indexWhere((i) => b.at(_slot) == i);
                  return SingleChildScrollView(
                    key: ValueKey('cards_${_slot.name}'),
                    controller: more ? _cards(at > 2 ? w * items.length + 24 - box.maxWidth : 0) : null,
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        for (final i in items)
                          SizedBox(
                            width: w,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              child: _ItemCard(
                                item: i,
                                owned: b.has(i),
                                placed: b.at(_slot) == i,
                                selected: _preview == null ? b.at(_slot) == i : _preview == i,
                                affordable: d.shortFor(i) == 0,
                                onTap: () => _tapItem(i),
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SizedBox(height: 56, child: _action(d)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _action(SaveData d) {
    final p = _preview;
    if (p != null) {
      final left = d.shortFor(p);
      final (unit, price) = p.isStamp ? ('도장', p.stamps) : ('별', p.price);
      return PrimaryButton(
        label: left <= 0 ? '$unit $price개로 놓기' : '$unit $left개가 더 필요해요',
        icon: left > 0 ? null : (p.isStamp ? Icons.pets : Icons.star_rounded),
        height: 52,
        fontSize: 20,
        onPressed: left <= 0 ? () => _buy(p) : null,
      );
    }
    final b = d.burrow;
    final small = BurrowData.smallMovesInAt - b.count, large = BurrowData.largeMovesInAt - b.count;
    final baby = BurrowData.babyMovesInAt - b.countIn(BurrowRoom.kitchen);
    final guest = BurrowData.guestMovesInAt - b.countIn(BurrowRoom.garden);
    final got = b.collectedIn(_room), all = BurrowData.totalIn(_room);
    final next = _room.next;
    final empty = next == null || b.isOpen(next) ? 0 : _room.slots.length - b.filled(_room);
    final hint =
        next != null && b.canDig(next)
            ? '오른쪽 벽에 금이 갔어요! 눌러 보세요'
            : got == all
            ? '모두 모았어요! 마음껏 바꿔 보세요.'
            : _room == BurrowRoom.kitchen
            ? (baby > 0
                ? '부엌에 $baby가지 더 놓으면 막내가 와요'
                : empty > 0
                ? '빈 자리 $empty곳을 채우면 새 방이 보여요'
                : '가구를 눌러 방에 먼저 대어 보세요')
            : _room == BurrowRoom.garden
            ? (guest > 0 ? '마당에 $guest가지 더 놓으면 큰 마멋이 와요' : '가구를 눌러 마당에 먼저 대어 보세요')
            : small > 0
            ? '$small가지 더 놓으면 작은 마멋이 이사 와요'
            : empty > 0
            ? '빈 자리 $empty곳을 채우면 새 방이 보여요'
            : large > 0
            ? '$large가지 더 놓으면 큰 마멋이 이사 와요'
            : '가구를 눌러 방에 먼저 대어 보세요';
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Row(
          children: [
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(hint, style: const TextStyle(color: Wood.text, fontSize: 16, height: 1.2)),
              ),
            ),
            const SizedBox(width: 10),
            Text('$got/$all', style: const TextStyle(color: _green, fontSize: 18, height: 1.2)),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          height: 11,
          decoration: BoxDecoration(
            color: Wood.creamDeep,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: Wood.innerLine, width: 1.2),
          ),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: got / all),
            duration: const Duration(milliseconds: 600),
            curve: Curves.easeOutCubic,
            builder:
                (_, v, __) => FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: v,
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: const Color(0xFF9CC45E), borderRadius: BorderRadius.circular(5)),
                  ),
                ),
          ),
        ),
      ],
    );
  }
}

/// 맨 위 풀밭: 뒤로 · 제목 · 쓸 수 있는 별. 아래로 땅속이 이어진다.
class _Top extends StatelessWidget {
  const _Top({required this.title, required this.stars});
  final String title;
  final int stars;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          bottom: 28,
          child: Image.asset(Wood.meadow, fit: BoxFit.cover, alignment: Alignment.bottomCenter),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: 40,
          child: Image.asset('$_img/grass_edge.webp', fit: BoxFit.cover, alignment: Alignment.topCenter),
        ),
        SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 34),
            child: SizedBox(
              height: 48,
              child: RibbonHeader(
                title: title,
                leading: RoundIconButton(
                  icon: Icons.arrow_back_rounded,
                  size: 44,
                  tooltip: '뒤로',
                  onPressed: () => Navigator.of(context).pop(),
                ),
                trailing: WoodPill(
                      padding: const EdgeInsets.fromLTRB(9, 4, 13, 7),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Image.asset(Wood.starFull, width: 24, height: 24, semanticLabel: '굴에서 쓸 수 있는 별'),
                          const SizedBox(width: 4),
                          TweenAnimationBuilder<double>(
                            tween: Tween(end: stars.toDouble()),
                            duration: const Duration(milliseconds: 600),
                            builder:
                                (_, v, __) => PillText(Text(
                                  '${v.round()}',
                                  style: const TextStyle(color: Wood.text, fontSize: 18, height: 1.1),
                                )),
                          ),
                        ],
                      ),
                    ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 자리 이름표.
class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.done,
    required this.stamp,
    required this.onTap,
  });
  final String label;
  final bool selected;

  /// 그 자리의 별 가구를 모두 모았는지.
  final bool done;

  /// 아직 사지 않은 도장 가구가 있는지.
  final bool stamp;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 13),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? Wood.yellow : Wood.creamDeep,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: selected ? Wood.outline : Wood.innerLine, width: selected ? 2 : 1.4),
          ),
          child: Row(
            children: [
              Text(label, style: TextStyle(color: selected ? Wood.text : Wood.textSub, fontSize: 16, height: 1.1)),
              if (done) ...[const SizedBox(width: 3), const Icon(Icons.check_rounded, size: 16, color: _green)],
              if (stamp) ...[const SizedBox(width: 4), const StampMark(size: 17)],
            ],
          ),
        ),
      ),
    );
  }
}

/// 가구 한 장: 그림 · 이름 · 값(가졌으면 놓기/놓임).
class _ItemCard extends StatelessWidget {
  const _ItemCard({
    required this.item,
    required this.owned,
    required this.placed,
    required this.selected,
    required this.affordable,
    required this.onTap,
  });
  final BurrowItem item;
  final bool owned;
  final bool placed;
  final bool selected;
  final bool affordable;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // 벽·바닥은 방 그림에서 그 무늬가 잘 보이는 한 조각만 보여 준다.
    final Widget art =
        item.slot.isSurface
            ? ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 76,
                height: 50,
                child: OverflowBox(
                  maxWidth: 234,
                  maxHeight: 288,
                  alignment: Alignment(0, item.slot.isWall ? 0.05 : 0.82),
                  child: Image.asset(item.asset, width: 234, height: 288, fit: BoxFit.fill),
                ),
              ),
            )
            : Image.asset(item.card, height: 54, fit: BoxFit.contain, filterQuality: FilterQuality.medium);
    final royal = item.isStamp;
    final text = royal ? RoyalCard.text : Wood.text, sub = royal ? RoyalCard.textSub : Wood.textSub;
    final body = Column(
      children: [
        SizedBox(
          height: 56,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [art, if (item.moving) const Positioned(right: -1, top: -3, child: _MovingMark())],
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(item.name, style: TextStyle(color: text, fontSize: 14.5, height: 1.15)),
        ),
        const Spacer(),
        if (owned)
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              placed ? '놓았어요' : '바꿔 놓기',
              style: TextStyle(
                color: placed ? (royal ? const Color(0xFFCDEB96) : _green) : sub,
                fontSize: 14,
                height: 1.15,
              ),
            ),
          )
        else
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (royal)
                StampMark(size: 18, dim: !affordable)
              else
                Image.asset(affordable ? Wood.starFull : Wood.starEmpty, width: 17, height: 17),
              SizedBox(width: royal ? 5 : 3),
              Text(
                '${royal ? item.stamps : item.price}',
                style: TextStyle(color: affordable ? text : sub, fontSize: 16, height: 1.1),
              ),
            ],
          ),
      ],
    );
    return Semantics(
      button: true,
      selected: selected,
      label: royal && !owned ? '도장 ${item.stamps}개로 사는 가구' : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child:
            royal
                ? RoyalCard(selected: selected, child: body)
                : AnimatedContainer(
                  duration: const Duration(milliseconds: 120),
                  height: 112,
                  padding: const EdgeInsets.fromLTRB(5, 7, 5, 6),
                  decoration: BoxDecoration(
                    color: selected ? const Color(0xFFFFF0C4) : Wood.creamDeep,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: selected ? Wood.outline : Wood.innerLine, width: selected ? 2.4 : 1.4),
                  ),
                  child: body,
                ),
      ),
    );
  }
}

/// 움직이는 효과가 있는 가구라는 표시.
class _MovingMark extends StatelessWidget {
  const _MovingMark();

  @override
  Widget build(BuildContext context) => Semantics(
    label: '움직이는 가구',
    child: Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        color: const Color(0xFFFFD95E),
        shape: BoxShape.circle,
        border: Border.all(color: Wood.outline, width: 1.4),
      ),
      child: const Icon(Icons.auto_awesome_rounded, size: 12, color: Wood.outline),
    ),
  );
}

/// 옆방으로 이어진 굴길. 누르거나 방을 옆으로 밀어 넘어간다.
class _Tunnel extends StatelessWidget {
  const _Tunnel({required this.to, required this.onTap, this.left = false});
  final BurrowRoom to;
  final bool left;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: left ? 0 : null,
      right: left ? null : 0,
      top: 346,
      width: 48,
      height: 92,
      child: Semantics(
        button: true,
        label: '${to.label}(으)로 가기',
        child: GestureDetector(
          key: ValueKey('tunnel_${to.name}'),
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: Transform.flip(flipX: left, child: Image.asset('$_img/tunnel.webp', fit: BoxFit.contain)),
              ),
              Breathing(
                amount: 0.12,
                period: const Duration(milliseconds: 1500),
                child: Icon(
                  left ? Icons.chevron_left_rounded : Icons.chevron_right_rounded,
                  size: 30,
                  color: const Color(0xFFFFF6E0),
                  shadows: const [Shadow(color: Color(0xCC4A2E22), blurRadius: 3)],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 새 방을 파낼 수 있을 때 오른쪽 벽에 간 금.
class _Crack extends StatelessWidget {
  const _Crack({required this.room, required this.onTap});
  final BurrowRoom room;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      right: 8,
      top: 336,
      width: 56,
      height: 112,
      child: Semantics(
        button: true,
        label: '금이 간 벽',
        child: GestureDetector(
          key: ValueKey('crack_${room.name}'),
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Breathing(
            amount: 0.06,
            period: const Duration(milliseconds: 1100),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.3, end: 1),
              duration: const Duration(milliseconds: 700),
              curve: Curves.elasticOut,
              builder: (_, v, child) => Transform.scale(scale: v, child: child),
              child: Image.asset('$_img/crack.webp', fit: BoxFit.contain),
            ),
          ),
        ),
      ),
    );
  }
}

/// 비어 있는 자리: 점선 동그라미와 더하기.
class _EmptySpot extends StatelessWidget {
  const _EmptySpot({required this.selected});
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final spot = SizedBox(width: 46, height: 46, child: CustomPaint(painter: _SpotPainter(selected)));
    return Center(
      child: selected ? Breathing(amount: 0.1, period: const Duration(milliseconds: 1300), child: spot) : spot,
    );
  }
}

class _SpotPainter extends CustomPainter {
  _SpotPainter(this.selected);
  final bool selected;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.width / 2 - 3;
    canvas.drawCircle(c, r, Paint()..color = selected ? const Color(0xE6F4CB6C) : const Color(0x73FFF6E0));
    final line =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round
          ..color = selected ? Wood.outline : const Color(0xE6FFF6E0);
    for (var i = 0; i < 12; i++) {
      canvas.drawArc(Rect.fromCircle(center: c, radius: r), i * pi / 6, pi / 11, false, line);
    }
    line.strokeWidth = 3.6;
    canvas.drawLine(c - const Offset(7, 0), c + const Offset(7, 0), line);
    canvas.drawLine(c - const Offset(0, 7), c + const Offset(0, 7), line);
  }

  @override
  bool shouldRepaint(_SpotPainter old) => old.selected != selected;
}

/// 가구가 통 하고 놓이는 연출(조명은 매달린 쪽이 고정된다).
class _Pop extends StatelessWidget {
  const _Pop({super.key, required this.child, this.hanging = false});
  final Widget child;
  final bool hanging;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.72, end: 1),
      duration: const Duration(milliseconds: 620),
      curve: Curves.elasticOut,
      builder:
          (_, v, child) => Transform.scale(
            scale: v,
            alignment: hanging ? Alignment.topCenter : Alignment.bottomCenter,
            child: child,
          ),
      child: child,
    );
  }
}

/// 새 가구 둘레로 퍼지는 반짝이.
class _Twinkle extends StatelessWidget {
  const _Twinkle({super.key});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1000),
      curve: Curves.easeOutCubic,
      builder: (_, t, __) {
        if (t >= 1) return const SizedBox.shrink();
        return Stack(
          children: [
            for (var i = 0; i < 10; i++)
              () {
                final a = i * pi / 5 + 0.3, r = (i.isEven ? 88.0 : 62.0) * t, s = i.isEven ? 26.0 : 18.0;
                return Positioned(
                  left: 100 + r * cos(a) - s / 2,
                  top: 100 + r * sin(a) - s / 2,
                  child: Opacity(
                    opacity: (1 - t).clamp(0.0, 1.0),
                    child: Image.asset(ArtAssets.sparkle, width: s, height: s),
                  ),
                );
              }(),
          ],
        );
      },
    );
  }
}

class _PreviewTag extends StatelessWidget {
  const _PreviewTag();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 5),
      decoration: BoxDecoration(
        color: const Color(0xE65E3E26),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFFF6E0), width: 1.6),
      ),
      child: const Text('미리 보는 중', style: TextStyle(color: Color(0xFFFFF6E0), fontSize: 14, height: 1.1)),
    );
  }
}

/// 마멋 머리 위 말풍선.
class _Say extends StatelessWidget {
  const _Say(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.6, end: 1),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutBack,
      builder: (_, v, child) => Transform.scale(scale: v, alignment: Alignment.bottomCenter, child: child),
      child: CustomPaint(
        painter: const _SayPainter(),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 18),
          child: Text(
            keepWords(text),
            textAlign: TextAlign.center,
            style: const TextStyle(color: Wood.text, fontSize: 15, height: 1.25),
          ),
        ),
      ),
    );
  }
}

class _SayPainter extends CustomPainter {
  const _SayPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height - 9, cx = size.width / 2;
    final p = Path.combine(
      PathOperation.union,
      Path()..addRRect(RRect.fromLTRBR(1, 1, size.width - 1, h, const Radius.circular(17))),
      Path()
        ..moveTo(cx - 8, h - 2)
        ..lineTo(cx, size.height - 1)
        ..lineTo(cx + 8, h - 2)
        ..close(),
    );
    canvas.drawPath(p, Paint()..color = const Color(0xFFFFFBF0));
    canvas.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..color = Wood.outline,
    );
  }

  @override
  bool shouldRepaint(_SayPainter old) => false;
}
