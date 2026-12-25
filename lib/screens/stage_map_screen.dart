import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/app_constants.dart';
import '../app/widgets/widgets.dart';
import '../art/marmot_sprite.dart';
import '../game/game_contract.dart';
import '../services/save_service.dart';
import 'game_flow.dart';
import 'map_scenery.dart';

/// 스테이지 지도: 잔디밭 위 징검다리 돌 1~100을 세로로 이어 올라가는 길.
class StageMapScreen extends StatefulWidget {
  const StageMapScreen({super.key});

  @override
  State<StageMapScreen> createState() => _StageMapScreenState();
}

class _StageMapScreenState extends State<StageMapScreen> {
  static const double _rowH = 112;
  static const double _pad = 70;
  static const double _topPad = 210; // 맨 위 하늘이 넉넉히 보이게
  late final ScrollController _scroll;
  int _cur = 0;
  late final ValueNotifier<MapZone> _zone;

  /// 화면 맨 아래에 걸린 스테이지(두 칸 단위). 길이 길어서 이 둘레의 돌과 배경만 그린다.
  late final ValueNotifier<int> _bottom;

  static double _offsetOf(int stage) => math.max(0, (stage - 3) * _rowH);

  @override
  void initState() {
    super.initState();
    _cur = SaveService.instance.data.currentStage;
    _scroll = ScrollController(initialScrollOffset: _offsetOf(_cur));
    _zone = ValueNotifier(MapZone.of(_cur));
    _bottom = ValueNotifier(_bottomOf(_offsetOf(_cur)));
    _scroll.addListener(_watchZone);
    _zone.addListener(_readAhead);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_scroll.hasClients) _watchZone(); // 처음 자리가 끝에 걸려 밀렸을 수 있다.
      _readAhead();
    });
    SaveService.instance.addListener(_followStage);
  }

  @override
  void dispose() {
    SaveService.instance.removeListener(_followStage);
    _scroll.dispose();
    _zone.dispose();
    _bottom.dispose();
    super.dispose();
  }

  static int _bottomOf(double offset) => ((offset - _pad) / _rowH / 2).floor() * 2 + 1;

  /// 지금 구역과 위아래 구역의 그림을 미리 읽는다.
  void _readAhead() {
    if (!mounted) return;
    for (final p in _zone.value.imagesNearby) {
      precacheImage(AssetImage(p), context, onError: (_, __) {});
    }
  }

  /// 화면 가운데에 보이는 구역을 바탕색에 알리고, 그릴 범위를 옮긴다.
  void _watchZone() {
    _bottom.value = _bottomOf(_scroll.offset);
    final mid = _scroll.offset + _scroll.position.viewportDimension / 2;
    _zone.value = MapZone.of(((mid - _pad) / _rowH + 1.5).floor().clamp(1, AppConstants.stageCount));
  }

  /// 새 돌이 열리면 그 돌이 보이게 부드럽게 올라간다.
  void _followStage() {
    final cur = SaveService.instance.data.currentStage;
    if (cur == _cur) return;
    _cur = cur;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.animateTo(
        _offsetOf(cur).clamp(0, _scroll.position.maxScrollExtent),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  // 돌 i(1부터)의 가로 위치(-1~1).
  double _dx(int i) => math.sin(i * 1.15) * 0.6;

  Future<void> _openEndless() async {
    final d = SaveService.instance.data;
    if (!d.endlessUnlocked) {
      await showMarmotPopup<void>(
        context,
        title: '무한 모드',
        child: _LockedBody('스테이지 ${AppConstants.endlessUnlockStage}를 깨면\n열려요!'),
        actions: (ctx) => [PrimaryButton(label: '알겠어요', height: 52, fontSize: 20, onPressed: () => Navigator.pop(ctx))],
      );
      return;
    }
    final left = d.bonus.endlessLeft(SaveService.now());
    final picked = await showMarmotPopup<Difficulty>(
      context,
      title: '무한 모드',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const MarmotSprite(pose: MarmotPose.wave, height: 74),
          const SizedBox(height: 6),
          const Text('판 크기를 골라 주세요', style: TextStyle(color: Wood.text, fontSize: 17)),
          Text(
            left > 0 ? '깨면 굴 꾸미기 별 1개 (오늘 $left개 남음)' : '오늘 굴 꾸미기 별은 다 받았어요',
            style: const TextStyle(color: Wood.textSub, fontSize: 15),
          ),
        ],
      ),
      actions:
          (ctx) => [
            for (final diff in Difficulty.values)
              PrimaryButton(
                label: '${diff.label}  ${diff.cols}x${diff.rows}',
                height: 52,
                fontSize: 19,
                onPressed: () => Navigator.pop(ctx, diff),
              ),
            SecondaryButton(label: '닫기', green: false, onPressed: () => Navigator.pop(ctx)),
          ],
    );
    if (picked != null && mounted) await GameFlow.playEndless(context, picked);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ZoneBackdrop(
        zone: _zone,
        child: SafeArea(
          child: ListenableBuilder(
            listenable: SaveService.instance,
            builder: (context, _) {
              final d = SaveService.instance.data;
              final cur = d.currentStage;
              final allDone = d.highestCleared >= AppConstants.stageCount;
              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                    child: SizedBox(
                      height: 52,
                      child: RibbonHeader(
                        title: '징검다리',
                        leading: RoundIconButton(
                          icon: Icons.arrow_back_rounded,
                          size: 44,
                          tooltip: '뒤로',
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                        trailing: _StarCount(d.totalStars),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: SecondaryButton(
                            label: '무한 모드',
                            icon: d.endlessUnlocked ? Icons.all_inclusive_rounded : Icons.lock_rounded,
                            height: 44,
                            fontSize: 16,
                            green: d.endlessUnlocked,
                            onPressed: _openEndless,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SecondaryButton(
                            label: '튜토리얼 다시 보기',
                            height: 44,
                            fontSize: 16,
                            green: false,
                            onPressed: () => GameFlow.playTutorial(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (d.winStreak > 0 && !allDone)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: StreakBar(streak: d.winStreak, nextStage: cur),
                    ),
                  Expanded(
                    // 나무 쟁반 틀 안에 잔디밭 길(게임 판과 같은 틀).
                    child: Container(
                      margin: const EdgeInsets.fromLTRB(10, 0, 10, 12),
                      padding: const EdgeInsets.fromLTRB(11, 11, 11, 14),
                      decoration: const BoxDecoration(
                        image: DecorationImage(image: AssetImage(Wood.frame), centerSlice: Wood.frameSlice),
                      ),
                      child: Container(
                        decoration: BoxDecoration(
                          color: Wood.meadowColor,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFF9C7048), width: 1.5),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: SingleChildScrollView(
                          controller: _scroll,
                          reverse: true,
                          child: LayoutBuilder(
                            builder: (context, c) {
                              final w = c.maxWidth;
                              final h = _pad + _topPad + _rowH * (AppConstants.stageCount - 1);
                              double yOf(double stage) => h - _pad - (stage - 1) * _rowH;
                              // 돌 i의 중심: 아래(1)에서 위(마지막)로.
                              Offset center(int i) => Offset(w / 2 + _dx(i) * (w / 2 - 58), yOf(i.toDouble()));
                              final points = [for (var i = 1; i <= AppConstants.stageCount; i++) center(i)];
                              final rows = (MediaQuery.sizeOf(context).height / _rowH).ceil();
                              return ValueListenableBuilder(
                                valueListenable: _bottom,
                                builder: (context, bottom, _) {
                                  // 큰 나무가 두 줄 높이라 아래로 세 줄, 위로도 넉넉히 더 그린다.
                                  final from = bottom - 3, to = bottom + rows + 4;
                                  bool seen(int stage) => stage >= from && stage <= to;
                                  return SizedBox(
                                    height: h,
                                    width: w,
                                    child: Stack(
                                      clipBehavior: Clip.none,
                                      children: [
                                        Positioned.fill(
                                          child: MapScenery(width: w, height: h, yOf: yOf, from: from, to: to),
                                        ),
                                        Positioned.fill(child: MapPebbles(points: points, from: from, to: to)),
                                        // 별빛 언덕이 멀리 있을 때는 반딧불을 치워 둔다.
                                        Positioned(
                                          left: 0,
                                          right: 0,
                                          top: yOf(MapZone.lake.first - 0.5),
                                          height: (MapZone.lake.first - MapZone.starry.first) * _rowH,
                                          child: IgnorePointer(
                                            child: ValueListenableBuilder(
                                              valueListenable: _zone,
                                              builder:
                                                  (_, z, __) =>
                                                      (z.index - MapZone.starry.index).abs() <= 1
                                                          ? const Fireflies()
                                                          : const SizedBox(),
                                            ),
                                          ),
                                        ),
                                        for (var i = math.max(1, from); i <= math.min(to, AppConstants.stageCount); i++)
                                          Positioned(
                                            key: ValueKey(i),
                                            left: center(i).dx - _Stone.width / 2,
                                            top: center(i).dy - 40,
                                            width: _Stone.width,
                                            height: 90,
                                            child: _Stone(
                                              stage: i,
                                              stars: d.stageStars[i] ?? 0,
                                              state:
                                                  i <= d.highestCleared
                                                      ? _StoneState.cleared
                                                      : (i == cur ? _StoneState.current : _StoneState.locked),
                                              onTap: () => _tapStone(i, i <= cur),
                                            ),
                                          ),
                                        // 지역 이름 푯말(돌에서 넓은 쪽 옆).
                                        for (final z in MapZone.values.where((z) => seen(z.first)))
                                          Positioned(
                                            left: _dx(z.first) < 0 ? center(z.first).dx + 54 : null,
                                            right: _dx(z.first) < 0 ? null : w - center(z.first).dx + 54,
                                            top: center(z.first).dy - 26,
                                            child: IgnorePointer(child: _AreaSign(z.label)),
                                          ),
                                        // 지금 갈 돌 옆에서 기다리는 마멋.
                                        if (!allDone && seen(cur))
                                          Positioned(
                                            left: _dx(cur) < 0 ? center(cur).dx - 94 : center(cur).dx + 38,
                                            top: center(cur).dy - 42,
                                            width: 56,
                                            child: const IgnorePointer(
                                              child: Breathing(
                                                amount: 0.03,
                                                child: MarmotSprite(size: MarmotSize.small, height: 62),
                                              ),
                                            ),
                                          ),
                                        if ((allDone || cur < AppConstants.stageCount) && seen(AppConstants.stageCount))
                                          Positioned(
                                            left: center(AppConstants.stageCount).dx - 100,
                                            top: center(AppConstants.stageCount).dy - 92,
                                            child: MarmotSprite(
                                              pose: allDone ? MarmotPose.victory : MarmotPose.hiding,
                                              height: 56,
                                            ),
                                          ),
                                      ],
                                    ),
                                  );
                                },
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> _tapStone(int stage, bool open) async {
    if (!open) {
      await showMarmotPopup<void>(
        context,
        title: '잠겨 있어요',
        child: _LockedBody('앞의 징검다리를 먼저 건너야\n스테이지 $stage에 갈 수 있어요.'),
        actions: (ctx) => [PrimaryButton(label: '알겠어요', height: 52, fontSize: 20, onPressed: () => Navigator.pop(ctx))],
      );
      return;
    }
    await GameFlow.playStage(context, stage);
  }
}

/// 잠긴 곳 안내: 자물쇠와 숨은 마멋, 안내 글.
class _LockedBody extends StatelessWidget {
  const _LockedBody(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 78,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.bottomCenter,
            children: [
              const MarmotSprite(pose: MarmotPose.hiding, height: 72),
              Positioned(right: -34, bottom: 2, child: Image.asset(Wood.lock, height: 38)),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Text(text, textAlign: TextAlign.center, style: const TextStyle(color: Wood.text, fontSize: 17, height: 1.35)),
      ],
    );
  }
}

/// 판에서 딴 별(별 셋). 굴에서 쓰는 별(별 하나)과 헷갈리지 않게 그림을 달리한다.
class _StarTrio extends StatelessWidget {
  const _StarTrio();

  @override
  Widget build(BuildContext context) => Semantics(
    label: '판에서 모은 별',
    child: SizedBox(
      width: 36,
      height: 24,
      child: Stack(
        children: [
          for (final (x, y, w) in const [(0.0, 7.0, 16.0), (20.0, 7.0, 16.0), (8.0, 0.0, 20.0)])
            Positioned(left: x, top: y, child: Image.asset(Wood.starFull, width: w, height: w)),
        ],
      ),
    ),
  );
}

/// 지도 오른쪽 위: 모은 별.
class _StarCount extends StatelessWidget {
  const _StarCount(this.stars);
  final int stars;

  @override
  Widget build(BuildContext context) {
    return WoodPill(
      padding: const EdgeInsets.fromLTRB(9, 4, 13, 7),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const _StarTrio(),
          const SizedBox(width: 4),
          PillText(
            Text.rich(
              TextSpan(
                text: '$stars',
                children: const [
                  TextSpan(
                    text: '/${AppConstants.stageCount * 3}',
                    style: TextStyle(color: Wood.textSub, fontSize: 13),
                  ),
                ],
              ),
              style: const TextStyle(color: Wood.text, fontSize: 18, height: 1.1),
            ),
          ),
        ],
      ),
    );
  }
}

/// 지역 이름 나무 푯말.
class _AreaSign extends StatelessWidget {
  const _AreaSign(this.label);
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        WoodBox(
          fill: const Color(0xFFEBCB9C),
          radius: 11,
          rimWidth: 4,
          depth: 2,
          padding: const EdgeInsets.fromLTRB(10, 3, 10, 4),
          child: Text(label, style: const TextStyle(color: Wood.text, fontSize: 15, height: 1.1)),
        ),
        Container(
          width: 8,
          height: 15,
          decoration: const BoxDecoration(
            color: Wood.rim,
            border: Border(
              left: BorderSide(color: Wood.outline, width: 1.6),
              right: BorderSide(color: Wood.outline, width: 1.6),
              bottom: BorderSide(color: Wood.outline, width: 1.6),
            ),
          ),
        ),
      ],
    );
  }
}

enum _StoneState { cleared, current, locked }

class _Stone extends StatefulWidget {
  const _Stone({required this.stage, required this.stars, required this.state, required this.onTap});
  final int stage;
  final int stars;
  final _StoneState state;
  final VoidCallback onTap;

  static const double width = 100, height = 78;

  @override
  State<_Stone> createState() => _StoneState2();
}

class _StoneState2 extends State<_Stone> {
  bool _down = false;

  // 숫자 색: 윗면이 밝은 돌에는 짙은 갈색, 이끼 돌에는 짙은 초록.
  static Color _ink(MapZone z) => switch (z) {
    MapZone.sprout => const Color(0xFF56683A),
    MapZone.field => const Color(0xFF7C4E20),
    MapZone.woods => const Color(0xFF6A3F20),
    MapZone.forest => const Color(0xFF34564A),
    MapZone.honey => const Color(0xFF7A4716),
    MapZone.starry => const Color(0xFF454A80),
    MapZone.lake => const Color(0xFF2F666E),
    MapZone.maple => const Color(0xFF84421F),
    MapZone.snow => const Color(0xFF46699A),
    MapZone.cherry => const Color(0xFF99506E),
    MapZone.cloud => const Color(0xFF4E74AC),
    MapZone.rainbow => const Color(0xFF7C5490),
    _ => const Color(0xFF6A5038),
  };

  @override
  Widget build(BuildContext context) {
    final zone = MapZone.of(widget.stage);
    final locked = widget.state == _StoneState.locked;
    final asset = zone.stone(switch (widget.state) {
      _StoneState.cleared => 'cleared',
      _StoneState.current => 'open',
      _StoneState.locked => 'locked',
    });
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? 0.94 : 1,
        duration: const Duration(milliseconds: 90),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            if (widget.state == _StoneState.current)
              const Positioned(left: 2, right: 2, top: 4, height: 62, child: _Glow()),
            Positioned(
              left: 0,
              top: 0,
              width: _Stone.width,
              height: _Stone.height,
              child: Image.asset(asset, fit: BoxFit.fill, gaplessPlayback: true),
            ),
            // 숫자는 윗면 가운데(그림 높이 78 중 33).
            Positioned(
              left: 0,
              right: 0,
              top: 13,
              height: 40,
              child: Center(
                child:
                    locked
                        ? Image.asset(Wood.lock, width: 27, height: 27)
                        : Text(
                          '${widget.stage}',
                          style: TextStyle(
                            color: _ink(zone),
                            fontSize: 28,
                            height: 1,
                            shadows: const [Shadow(color: Color(0xCCFFFFFF), offset: Offset(0, 1.6))],
                          ),
                        ),
              ),
            ),
            if (!locked) Positioned(left: 0, right: 0, top: 64, child: Center(child: _StonePlate(stars: widget.stars))),
          ],
        ),
      ),
    );
  }
}

/// 돌 앞면에 걸린 별 명패. 어느 구역 바탕에서도 별이 또렷하다.
class _StonePlate extends StatelessWidget {
  const _StonePlate({required this.stars});
  final int stars;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 1, 6, 2),
      decoration: BoxDecoration(
        color: const Color(0xFFFCF3DC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Wood.outline, width: 1.6),
        boxShadow: const [BoxShadow(color: Color(0x66503820), offset: Offset(0, 2))],
      ),
      child: StarRow(filled: stars, size: 17),
    );
  }
}

/// 지금 갈 돌 둘레 노란 빛(천천히 깜빡).
class _Glow extends StatefulWidget {
  const _Glow();

  @override
  State<_Glow> createState() => _GlowState();
}

class _GlowState extends State<_Glow> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder:
          (context, _) => DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.rectangle,
              borderRadius: const BorderRadius.all(Radius.elliptical(60, 40)),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFFE169).withValues(alpha: 0.55 + _c.value * 0.4),
                  blurRadius: 16 + _c.value * 8,
                  spreadRadius: 5 + _c.value * 3,
                ),
              ],
            ),
          ),
    );
  }
}
