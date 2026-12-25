import 'dart:async';
import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../app/palette.dart';
import '../../app/widgets/sparks.dart';
import '../../art/art_assets.dart';
import '../../art/marmot_acts.dart';
import '../../art/marmot_sprite.dart';
import '../../services/save_service.dart';
import '../engine/engine.dart';
import 'game_art.dart';
import 'game_controller.dart';
import 'hurt_fx.dart';
import 'stream_view.dart';

/// 칸 기준 크기(pt). 판은 항상 화면에 통째로 맞추므로 큰 판은 이보다 작아질 수 있다.
const double kMinCellSize = 44;
const double kMaxCellSize = 72;

/// 쌀과자 메뉴를 띄우는 길게 누르기 시간(기본 500ms의 절반 이하). [kCellTapMax]보다는 길어야 한다.
const Duration kCellLongPress = Duration(milliseconds: 240);

/// 이보다 짧게 눌렀다 뗐을 때만 칸을 연다(메뉴를 띄우려다 일찍 뗀 경우는 무시).
const Duration kCellTapMax = Duration(milliseconds: 200);

/// 판 둘레 나무 틀 여백.
const EdgeInsets kSlabPadding = GameArt.boardPadding;

/// 게임 화면이 판의 칸 위치를 알아낼 때 쓰는 손잡이.
class BoardHandle {
  final GlobalKey gridKey = GlobalKey();
  double cellSize = kMinCellSize;
  BoardLayout layout = BoardLayout(1, 1);

  /// 칸의 화면(전역) 좌표 사각형. 아직 안 그려졌으면 null.
  Rect? globalRectOf(int cell) {
    final box = gridKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.attached) return null;
    final r = _cellRect(layout, cell, cellSize);
    return Rect.fromPoints(box.localToGlobal(r.topLeft), box.localToGlobal(r.bottomRight));
  }
}

/// 칸을 감싼 사각형(칸들이 놓이는 자리의 왼쪽 위 기준). [cs]는 칸 너비.
Rect _cellRect(BoardLayout l, int cell, double cs) =>
    Rect.fromLTWH(l.leftOf(cell) * cs, l.topOf(cell) * cs, cs, l.cellHeight * cs);

/// 잔디밭 판. 칸 그리기 + 깨어난 마멋 남은 턴·힌트·도망 연출 겹.
class BoardView extends StatefulWidget {
  const BoardView({
    super.key,
    required this.controller,
    required this.handle,
    required this.onTap,
    required this.onLongPress,
    this.onInteract,
  });

  final GameController controller;
  final BoardHandle handle;
  final ValueChanged<int> onTap;
  final ValueChanged<int> onLongPress;

  /// 판을 만지기 시작하면(쌀과자 메뉴 닫기용). 지금은 확대·이동이 없어 부르지 않는다.
  final VoidCallback? onInteract;

  @override
  State<BoardView> createState() => _BoardViewState();
}

class _BoardViewState extends State<BoardView> with SingleTickerProviderStateMixin {
  final _sparks = SparkController();

  /// 새 판이 열릴 때 덤불이 가운데부터 물결치며 돋아난다. 풀던 판이면 바로 보인다.
  late final _grow = AnimationController(vsync: this, duration: const Duration(milliseconds: 720), value: 1);

  @override
  void initState() {
    super.initState();
    final c = widget.controller;
    c.onFx = _onFx;
    if (!c.started && c.timing.scale > 0) {
      _grow.forward(from: 0);
    } else {
      _grow.value = 1;
    }
  }

  @override
  void dispose() {
    widget.controller.onFx = null;
    _grow.dispose();
    _sparks.dispose();
    super.dispose();
  }

  static const _greens = [Color(0xFF9CC45E), Color(0xFFB9D67A), Color(0xFF7FA848)];
  static const _soils = [Color(0xFFC79A6A), Color(0xFFE2C296)];
  static const _papers = [
    Color(0xFFF4CB6C),
    Color(0xFFE9806E),
    Color(0xFF9CC45E),
    Color(0xFFFFF4DC),
    Color(0xFF8CC7D6),
    Color(0xFFF2A3A0),
  ];

  void _onFx(BoardFx fx) {
    if (!mounted || widget.controller.timing.scale == 0) return;
    final l = widget.handle.layout, cs = widget.handle.cellSize;
    Rect rectOf(int cell) => _cellRect(l, cell, cs);
    switch (fx) {
      case DigFx(:final cells):
        for (var i = 0; i < cells.length; i++) {
          // 누른 칸은 와락, 이어 열리는 칸은 두세 알씩만.
          _dig(rectOf(cells[i]), cs, i == 0 ? 11 : (cells.length > 24 ? 2 : 3), min(i * 14, 380) / 1000);
        }
      case SweepFx(:final cells):
        for (final c in cells) {
          _dig(rectOf(c), cs, 3, 0);
        }
      case FeedFx(:final cell, :final combo, :final last, :final left):
        final r = rectOf(cell);
        _sparks.hush();
        _sparks.burst(r.center, reach: cs * (0.9 + 0.05 * min(combo, 8)), count: 9 + min(combo, 8));
        _sparks.add([
          for (var i = 0; i < 3; i++)
            Spark(
              at: r.center + Offset(_sparks.between(-0.3, 0.3) * cs, -cs * 0.2),
              velocity: Offset(_sparks.between(-0.8, 0.8) * cs, -cs * _sparks.between(1.6, 2.6)),
              life: 0.95,
              delay: 0.12 * i,
              size: cs * 0.13,
              color: const Color(0xFFF2857A),
              shape: SparkShape.heart,
            ),
        ]);
        _say(praiseFor(combo), r, cs, combo);
        // 마지막 하나가 남으면 한 번 더 두근거리게.
        if (left == 1 && !last) {
          _sparks.say(
            SparkText(
              '이제 한 마리!',
              at: Offset(l.width * cs / 2, l.height * cs / 2),
              size: min(38, l.width * cs / 8),
              color: const Color(0xFFE9806E),
              delay: 0.75,
              life: 1.15,
            ),
          );
        }
      case CheerFx(:final cells):
        _sparks.hush();
        for (final c in cells) {
          final r = rectOf(c);
          _sparks.add([
            for (var i = 0; i < min(10, 150 ~/ cells.length); i++)
              Spark(
                at: r.center,
                velocity: Offset(_sparks.between(-3.2, 3.2) * cs, -cs * _sparks.between(5, 11)),
                gravity: cs * 9,
                life: _sparks.between(0.9, 1.5),
                delay: _sparks.between(0, 0.25),
                size: cs * _sparks.between(0.09, 0.15),
                spin: _sparks.between(-9, 9),
                angle: _sparks.between(0, 6),
                color: _papers[_sparks.random.nextInt(_papers.length)],
                shape: SparkShape.paper,
              ),
          ]);
        }
    }
  }

  /// 칸에서 풀잎과 흙 알갱이가 튀어 오른다.
  void _dig(Rect r, double cs, int n, double delay) => _sparks.add([
    for (var i = 0; i < n; i++)
      () {
        final leaf = i % 3 != 2;
        return Spark(
          at: r.center + Offset(_sparks.between(-0.3, 0.3) * cs, _sparks.between(-0.2, 0.2) * cs),
          velocity: Offset(_sparks.between(-2.6, 2.6) * cs, -cs * _sparks.between(1.8, 4.6)),
          gravity: cs * 11,
          life: _sparks.between(0.45, 0.7),
          delay: delay,
          size: cs * (leaf ? _sparks.between(0.1, 0.16) : _sparks.between(0.07, 0.11)),
          spin: _sparks.between(-9, 9),
          angle: _sparks.between(0, 6),
          color: leaf ? _greens[i % _greens.length] : _soils[i % _soils.length],
          shape: leaf ? SparkShape.blade : SparkShape.crumb,
        );
      }(),
  ]);

  /// 칸 위에 칭찬을 띄운다. 판 밖으로 나가지 않게 안쪽으로 당긴다.
  void _say(String text, Rect r, double cs, int combo) {
    const colors = [Color(0xFF8DB84E), Color(0xFFE8A33C), Color(0xFFE9806E), Color(0xFFC274B4)];
    final size = (cs * (0.4 + 0.02 * min(combo, 8))).clamp(16.0, 30.0);
    final width = widget.handle.layout.width * cs;
    final probe = SparkText(text, at: Offset.zero, size: size, color: colors[0]);
    final half = min(width / 2, probe.width / 2 + size * 0.2);
    _sparks.say(
      SparkText(
        text,
        at: Offset(r.center.dx.clamp(half, width - half), r.top - size * 0.25),
        size: size,
        color: colors[min(combo - 1, 7) ~/ 2],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return LayoutBuilder(
      builder: (context, box) {
        // 판은 잘리지 않게 항상 주어진 칸에 통째로 맞춘다(큰 판은 칸이 작아진다).
        final l = c.layout;
        final double fit;
        if (l.isHex) {
          final frame = GameArt.hexBoardSize(l.width, l.height);
          fit = min(box.maxWidth / frame.width, box.maxHeight / frame.height);
        } else {
          final availW = box.maxWidth - kSlabPadding.horizontal;
          final availH = box.maxHeight - kSlabPadding.vertical;
          fit = min(availW / l.width, availH / l.height);
        }
        final cs = max(1.0, min(fit, kMaxCellSize).floorToDouble());
        widget.handle
          ..cellSize = cs
          ..layout = l;
        return Center(
          child: _Board(
            controller: c,
            handle: widget.handle,
            cs: cs,
            onTap: widget.onTap,
            onLongPress: widget.onLongPress,
            grow: _grow,
            sparks: _sparks,
          ),
        );
      },
    );
  }
}

class _Board extends StatelessWidget {
  const _Board({
    required this.controller,
    required this.handle,
    required this.cs,
    required this.onTap,
    required this.onLongPress,
    required this.grow,
    required this.sparks,
  });

  final Animation<double> grow;
  final SparkController sparks;
  final GameController controller;
  final BoardHandle handle;
  final double cs;
  final ValueChanged<int> onTap;
  final ValueChanged<int> onLongPress;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final dim = SaveService.instance.settings.dimRemaining;
    final hint = c.hint;
    final start = c.startCell;
    final l = c.layout;
    // 틀 전체 크기와, 그 안에서 칸들이 놓이는 자리.
    final grid = Size(l.width, l.height) * cs;
    final frame = l.isHex ? GameArt.hexBoardSize(l.width, l.height) * cs : kSlabPadding.inflateSize(grid);
    final origin =
        l.isHex
            ? Offset((frame.width - grid.width) / 2, (frame.height - grid.height) / 2 - GameArt.hexBoardLift * cs)
            : Offset(kSlabPadding.left, kSlabPadding.top);
    Rect rectOf(int cell) => _cellRect(l, cell, cs);
    bool leftHalf(int cell) => l.leftOf(cell) + 0.5 < l.width / 2 + 0.01;
    return SizedBox(
      width: frame.width,
      height: frame.height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child:
                l.isHex
                    ? Image.asset(
                      GameArt.hexBoard(l.hexSize),
                      fit: BoxFit.fill,
                      gaplessPlayback: true,
                      filterQuality: FilterQuality.medium,
                    )
                    : Image.asset(
                      GameArt.boardFrame,
                      centerSlice: GameArt.boardFrameSlice,
                      fit: BoxFit.fill,
                      gaplessPlayback: true,
                    ),
          ),
          ...(l.isHex ? _hexDecorations(frame.width, frame.height) : _decorations(frame.width, frame.height)),
          Positioned(
            left: origin.dx,
            top: origin.dy,
            width: grid.width,
            height: grid.height,
            child: Stack(
              key: handle.gridKey,
              clipBehavior: Clip.none,
              children: [
                for (var i = 0; i < c.cellCount; i++)
                  Positioned.fromRect(
                    rect: rectOf(i),
                    child: _CellPress(
                      label: cellLabel(c, i),
                      hex: l.isHex,
                      pressable: c.stateAt(i) == CellState.closed && !c.isFedAt(i),
                      onTap: () => onTap(i),
                      onLongPress: () => onLongPress(i),
                      child: _Grow(
                        grow: grow,
                        // 가운데에서 멀수록 늦게.
                        late: min(1, l.distance(i, _middleOf(l)) / max(1, l.width * 0.75)),
                        child: CellTile(
                          key: ValueKey(i),
                          row: l.rowOf(i),
                          col: l.colOf(i),
                          size: cs,
                          hex: l.isHex,
                          state: c.stateAt(i),
                          cookies: c.cookiesAt(i),
                          number: c.numberAt(i),
                          fog: c.fogAt(i),
                          dim: dim && c.remainingAt(i) == 0,
                          weight: c.weightAt(i),
                          timer: c.timerAt(i),
                          isStart: start == i,
                          eating: c.eating.contains(i),
                          fed: c.isFedAt(i),
                          revealDelay: c.revealOrder[i] ?? 0,
                          sweep: c.sweeping.contains(i),
                          stepDir: leftHalf(i) ? -1 : 1,
                          nudge: c.nudges[i] ?? 0,
                          cheer: c.cheering,
                        ),
                      ),
                    ),
                  ),
                if (l.stream.isNotEmpty) Positioned.fill(child: StreamView(layout: l, cellSize: cs)),
                // 둘 다 찾은 짝꿍 사이의 하트.
                for (final (a, b) in c.fedPairs)
                  Positioned.fromRect(
                    key: ValueKey('pair$a-$b'),
                    rect: Rect.fromCenter(
                      center: Offset.lerp(rectOf(a).center, rectOf(b).center, 0.5)!,
                      width: cs * 0.36,
                      height: cs * 0.36,
                    ),
                    child: const PairHeart(),
                  ),
                // 깨어난 마멋 머리 위 남은 턴.
                for (final e in c.timers.entries)
                  Positioned(
                    left: rectOf(e.key).left + cs * 0.42,
                    top: rectOf(e.key).top - cs * 0.42,
                    width: cs * 0.7,
                    height: cs * 0.7,
                    child: IgnorePointer(child: _TimerNumber(value: e.value, size: cs)),
                  ),
                // 힌트가 까닭으로 드는 숫자들. 어느 숫자를 보라는 것인지 함께 반짝인다.
                if (hint != null)
                  for (final i in hint.sources)
                    if (c.stateAt(i) == CellState.opened)
                      Positioned.fromRect(
                        key: ValueKey('source$i'),
                        rect: rectOf(i),
                        child: IgnorePointer(child: PulseRing(image: l.isHex ? GameArt.hexGlow : GameArt.glowRing)),
                      ),
                if (hint != null)
                  Positioned.fromRect(
                    rect: Rect.fromCenter(
                      center: rectOf(hint.cell).center,
                      width: cs * GameArt.glowRingScale,
                      height: cs * l.cellHeight * GameArt.glowRingScale,
                    ),
                    child: IgnorePointer(child: PulseRing(image: l.isHex ? GameArt.hexGlow : GameArt.glowRing)),
                  ),
                if (c.heartLostCell case final lost?)
                  Positioned.fromRect(
                    key: ValueKey('heart${c.heartLostSerial}'),
                    rect: rectOf(lost),
                    child: LostHeart(size: cs),
                  ),
                for (final f in c.flees)
                  _FleeRunner(
                    key: ValueKey('flee${f.id}'),
                    weight: f.weight,
                    cell: rectOf(f.cell),
                    right: !leftHalf(f.cell),
                    boardWidth: grid.width,
                  ),
                Positioned.fill(child: SparkLayer(controller: sparks)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

int _middleOf(BoardLayout l) => l.isHex ? l.length ~/ 2 : (l.rows ~/ 2) * l.cols + l.cols ~/ 2;

/// 화면 읽기가 읽어 주는 칸 이름. 눈에 보이는 것만 말한다(닫힌 칸의 마멋은 알려 주지 않는다).
String cellLabel(GameController c, int cell) {
  final l = c.layout;
  String place(int i) => '${l.rowOf(i) + 1}행 ${l.colOf(i) + 1}열';
  String marmot() => switch (c.weightAt(cell)) { 1 => '작은 마멋', 2 => '중간 마멋', _ => '큰 마멋' };
  final fog = c.fogAt(cell), number = c.numberAt(cell) ?? 0, cookies = c.cookiesAt(cell);
  final done = SaveService.instance.settings.dimRemaining && c.remainingAt(cell) == 0;
  final across = [
    for (final (a, b) in l.stream)
      if (a == cell) place(b) else if (b == cell) place(a),
  ];
  return [
    place(cell),
    ...switch (c.stateAt(cell)) {
      CellState.closed when c.isFedAt(cell) => ['${marmot()} 찾음'],
      CellState.closed => ['닫힘', if (cookies > 0) '쌀과자 $cookies개', if (c.startCell == cell) '시작 칸'],
      CellState.opened when fog != null => ['안개 숫자 $fog 또는 ${fog + 1}', if (done) '둘레 다 찾음'],
      CellState.opened when number > 0 => ['숫자 $number', if (done) '둘레 다 찾음'],
      CellState.opened => ['빈 칸'],
      CellState.awake => ['깨어난 ${marmot()}'],
      CellState.calmed => ['잠든 ${marmot()}'],
      CellState.fled => ['마멋이 도망간 구멍'],
    },
    if (across.isNotEmpty) '냇물 건너 ${across.join(', ')}',
    if (c.hint?.cell == cell) '힌트가 가리키는 칸',
    if (c.hint?.sources.contains(cell) ?? false) '힌트의 근거 숫자',
  ].join(', ');
}

/// 이어 맞힌 수에 따른 칭찬.
String praiseFor(int combo) => switch (combo) {
  1 => '냠냠!',
  2 => '좋아요!',
  3 => '3연속!',
  4 => '멋져요!',
  5 => '5연속!',
  6 => '대단해요!',
  7 => '7연속!',
  8 => '굉장해요!',
  _ => '$combo연속!',
};

/// 판이 처음 나타날 때 칸이 쏙 돋아난다. 돋는 동안에도 누를 수 있다.
class _Grow extends StatelessWidget {
  const _Grow({required this.grow, required this.late, required this.child});
  final Animation<double> grow;

  /// 늦게 돋는 정도(0~1).
  final double late;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: grow,
    builder: (_, child) {
      final t = ((grow.value - late * 0.55) / 0.45).clamp(0.0, 1.0);
      return Transform.scale(scale: Curves.easeOutBack.transform(t), transformHitTests: false, child: child);
    },
    child: child,
  );
}

/// 짝꿍 둘을 다 찾으면 사이에 톡 튀어나오는 하트.
class PairHeart extends StatelessWidget {
  const PairHeart({super.key});

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 520),
      curve: Curves.elasticOut,
      builder: (_, k, child) => Transform.scale(scale: k, child: child),
      child: Image.asset(ArtAssets.heartFull, gaplessPlayback: true),
    ),
  );
}

/// 판 모서리 장식(새싹·버섯·클로버·잔디). 판 밖으로 살짝 걸친다.
List<Widget> _decorations(double w, double h) {
  Widget deco(String a, double height) => IgnorePointer(child: Image.asset(a, height: height, gaplessPlayback: true));
  return [
    Positioned(left: 2, top: -26, child: deco(GameArt.decoSprout, 32)),
    Positioned(left: 30, top: -14, child: deco(GameArt.decoSprout, 20)),
    Positioned(right: -6, top: -30, child: deco(GameArt.decoMushrooms, 36)),
    Positioned(left: -7, bottom: 10, child: deco(GameArt.decoMushrooms, 22)),
    Positioned(right: -7, bottom: -8, child: deco(GameArt.decoClover, 28)),
    Positioned(left: 18, bottom: -10, child: deco(GameArt.decoGrass, 16)),
    Positioned(left: w * 0.55, bottom: -10, child: deco(GameArt.decoGrass, 14)),
    Positioned(left: 4, bottom: -48, child: deco(GameArt.decoDandelion, 34)),
    Positioned(left: 34, bottom: -40, child: deco(GameArt.decoDandelion, 24)),
    Positioned(left: w * 0.62, bottom: -46, child: deco(GameArt.decoDandelion, 28)),
  ];
}

/// 육각형 판 장식: 비스듬한 네 모서리의 빈 풀밭에 놓는다.
List<Widget> _hexDecorations(double w, double h) {
  Widget deco(String a, double height) => IgnorePointer(child: Image.asset(a, height: height, gaplessPlayback: true));
  return [
    Positioned(left: w * 0.05, top: h * 0.10, child: deco(GameArt.decoSprout, 38)),
    Positioned(left: w * 0.14, top: h * 0.03, child: deco(GameArt.decoSprout, 24)),
    Positioned(right: w * 0.03, top: h * 0.07, child: deco(GameArt.decoMushrooms, 44)),
    Positioned(left: w * 0.02, bottom: h * 0.16, child: deco(GameArt.decoMushrooms, 26)),
    Positioned(left: w * 0.08, bottom: h * 0.02, child: deco(GameArt.decoDandelion, 40)),
    Positioned(left: w * 0.17, bottom: -h * 0.03, child: deco(GameArt.decoDandelion, 28)),
    Positioned(right: w * 0.04, bottom: h * 0.10, child: deco(GameArt.decoClover, 34)),
    Positioned(right: w * 0.13, bottom: -h * 0.01, child: deco(GameArt.decoDandelion, 32)),
    Positioned(left: w * 0.46, bottom: -8, child: deco(GameArt.decoGrass, 16)),
  ];
}

/// 숫자가 클수록 진한 색(흙 위 갈색 → 진한 적갈색 → 가지색).
Color sniffColor(int n) {
  const ramp = [
    Color(0xFF6E4A2C), // 1
    Color(0xFF7A3F1E), // 2
    Color(0xFF8E3420), // 3
    Color(0xFF7E2A2C), // 4
    Color(0xFF68263C), // 5
    Color(0xFF552244), // 6
    Color(0xFF3F1E3A), // 7+
  ];
  return ramp[(n - 1).clamp(0, ramp.length - 1)];
}

MarmotSize _sizeOf(int w) => MarmotSize.fromWeight(w.clamp(1, 3));

/// 칸 하나. 상태가 바뀌면 스스로 짧은 연출(열림·깨어남·한 발·쌀과자 통통)을 한다.
class CellTile extends StatefulWidget {
  const CellTile({
    super.key,
    required this.row,
    required this.col,
    required this.size,
    required this.state,
    required this.cookies,
    required this.number,
    this.fog,
    required this.dim,
    required this.weight,
    required this.timer,
    required this.isStart,
    required this.eating,
    this.fed = false,
    required this.revealDelay,
    this.sweep = false,
    required this.stepDir,
    this.hex = false,
    this.nudge = 0,
    this.cheer = false,
  });

  /// 바뀔 때마다 살랑 흔들린다(숫자를 톡 눌러 둘레를 볼 때).
  final int nudge;

  /// 판을 다 깨 먹은 마멋이 만세를 부르는 중.
  final bool cheer;

  /// 육각형 칸(너비 [size], 높이는 그 1.155배). 마멋·쌀과자 그림은 네모 칸과 같은 크기로 가운데에 놓는다.
  final bool hex;

  final int row;
  final int col;
  final double size;
  final CellState state;
  final int cookies;
  final int? number;

  /// 안개 숫자의 낮은 쪽 값. "2~3"처럼 두 값으로 보인다.
  final int? fog;
  final bool dim;
  final int weight;
  final int? timer;
  final bool isStart;
  final bool eating;

  /// 숫자로 확정돼 마멋이 나와 쌀과자를 먹은 닫힌 칸.
  final bool fed;
  final int revealDelay;

  /// 마지막 마멋 뒤 저절로 열리는 칸: 덤불이 튀어 올라 사라지고 바닥이 통통 나타난다.
  final bool sweep;

  /// 깨어난 마멋이 한 발씩 나아갈 쪽(−1 왼쪽, 1 오른쪽: 가까운 판 가장자리).
  final int stepDir;

  @override
  State<CellTile> createState() => _CellTileState();
}

class _CellTileState extends State<CellTile> with TickerProviderStateMixin {
  late final _reveal = AnimationController(vsync: this, duration: const Duration(milliseconds: 240), value: 1);
  late final _wake = AnimationController(vsync: this, duration: const Duration(milliseconds: 520), value: 1);
  late final _hop = AnimationController(vsync: this, duration: const Duration(milliseconds: 280), value: 1);
  late final _bounce = AnimationController(vsync: this, duration: const Duration(milliseconds: 240), value: 1);
  late final _nudge = AnimationController(vsync: this, duration: const Duration(milliseconds: 460), value: 1);
  AnimationController? _pulse;

  @override
  void initState() {
    super.initState();
    // 늦은 초기화를 dispose에서 처음 건드리지 않도록 미리 만든다.
    for (final c in [_reveal, _wake, _hop, _bounce, _nudge]) {
      c.value = 1;
    }
    _syncPulse();
  }

  void _syncPulse() {
    if (widget.isStart && _pulse == null) {
      _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);
    } else if (!widget.isStart && _pulse != null) {
      _pulse!.dispose();
      _pulse = null;
    }
  }

  @override
  void didUpdateWidget(CellTile old) {
    super.didUpdateWidget(old);
    _syncPulse();
    if (old.state == CellState.closed && widget.state == CellState.opened) {
      _reveal.value = 0;
      _reveal.duration = Duration(milliseconds: widget.sweep ? 440 : 340);
      final delay = min(widget.revealDelay * 14, 380);
      Future<void>.delayed(Duration(milliseconds: delay), () {
        if (mounted) _reveal.forward(from: 0);
      });
    }
    if (widget.state == CellState.awake && old.state != CellState.awake) {
      _wake.forward(from: 0);
    }
    if (widget.timer != null && old.timer != null && widget.timer != old.timer) {
      _hop.forward(from: 0);
    }
    if (widget.cookies != old.cookies && widget.cookies > 0) {
      _bounce.forward(from: 0);
    }
    if (widget.fed && !old.fed) {
      _wake.forward(from: 0);
    }
    if (widget.nudge != old.nudge) _nudge.forward(from: 0);
    // 이 숫자의 마멋을 다 찾았다: 통 튀고 옅어진다.
    if (widget.dim && !old.dim && old.state == CellState.opened) _bounce.forward(from: 0);
  }

  @override
  void dispose() {
    _reveal.dispose();
    _wake.dispose();
    _hop.dispose();
    _bounce.dispose();
    _nudge.dispose();
    _pulse?.dispose();
    super.dispose();
  }

  double get _h => widget.hex ? widget.size * BoardLayout.hexAspect : widget.size;

  /// 칸을 꽉 채우는 바닥 그림.
  Widget _ground(String square, String hex) => Image.asset(
    widget.hex ? hex : square,
    width: widget.size,
    height: _h,
    fit: BoxFit.fill,
    gaplessPlayback: true,
    filterQuality: FilterQuality.medium,
  );

  Widget _img(String path) => Image.asset(
    path,
    width: widget.size,
    height: widget.size,
    fit: BoxFit.fill,
    gaplessPlayback: true,
    filterQuality: FilterQuality.medium,
  );

  Widget get _glow =>
      Image.asset(widget.hex ? GameArt.hexGlow : GameArt.glowRing, fit: BoxFit.fill, gaplessPlayback: true);

  /// 촤르르 열리는 한 칸: 덤불이 살짝 돌며 튀어 오르고, 바닥이 통통, 반짝이 하나.
  Widget _sweepPop(double t, Widget floor, Widget bush) {
    final s = widget.size;
    final out = Curves.easeOutCubic.transform((t / 0.75).clamp(0.0, 1.0));
    final side = (widget.row * 3 + widget.col).isEven ? 1.0 : -1.0;
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        Transform.scale(scale: 0.72 + 0.28 * Curves.easeOutBack.transform(t), child: floor),
        if (out < 1)
          Opacity(
            opacity: 1 - out,
            child: Transform.translate(
              offset: Offset(side * s * 0.12 * out, -s * 0.5 * out),
              child: Transform.rotate(
                angle: side * 0.4 * out,
                child: Transform.scale(scale: 1 + 0.12 * sin(pi * out) - 0.3 * out, child: bush),
              ),
            ),
          ),
        Positioned(
          left: s * (0.5 + side * 0.22 - 0.2),
          top: s * (0.12 - 0.3 * out),
          width: s * 0.4,
          height: s * 0.4,
          child: Opacity(opacity: sin(pi * t), child: Image.asset(ArtAssets.sparkle)),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    final closedTile = _ground(GameArt.bushAt(widget.row, widget.col), GameArt.hexBushAt(widget.row, widget.col));
    switch (widget.state) {
      case CellState.closed when widget.fed:
        return Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            // 잔디 뚜껑 없이 흙구멍만 두고, 쌀과자를 먹은 마멋(배 숫자 = 무게)이 솟아오른다.
            _ground(GameArt.hole, GameArt.hexHole),
            AnimatedBuilder(
              animation: _wake,
              builder: (context, child) {
                final w = Curves.easeOutBack.transform(_wake.value.clamp(0.0, 1.0));
                return Transform.translate(
                  offset: Offset(0, (1 - w) * s * 0.5),
                  child: Transform.scale(
                    scale: widget.eating ? 1.08 : 1.0,
                    alignment: Alignment.bottomCenter,
                    child: child,
                  ),
                );
              },
              child: _FedMarmot(
                size: s,
                weight: widget.weight,
                seed: widget.row * 7919 + widget.col * 104729 + widget.weight,
                intro: _wake.value < 1,
                cheer: widget.cheer,
                cheerDelay: (widget.row + widget.col) * 45,
              ),
            ),
            // 맞혔다는 반짝임: 마멋이 나올 때 둘레에서 한 번.
            for (final (dx, dy, k) in const [(-0.12, -0.08, 0.34), (0.8, -0.14, 0.42), (0.86, 0.5, 0.26)])
              Positioned(
                left: s * dx,
                top: s * dy,
                width: s * k,
                height: s * k,
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _wake,
                    builder: (_, child) {
                      final v = _wake.value;
                      if (v >= 1) return const SizedBox.shrink();
                      final b = sin(pi * v);
                      return Opacity(opacity: b, child: Transform.scale(scale: 0.4 + b * 0.8, child: child));
                    },
                    child: Image.asset(ArtAssets.sparkle),
                  ),
                ),
              ),
          ],
        );
      case CellState.closed:
        return Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            AnimatedBuilder(
              animation: _nudge,
              builder: (_, child) {
                final v = _nudge.value;
                if (v == 1) return child!;
                return Transform.rotate(
                  angle: sin(v * pi * 5) * (1 - v) * 0.13,
                  child: Transform.scale(scale: 1 + 0.07 * sin(pi * v), child: child),
                );
              },
              child: closedTile,
            ),
            if (widget.cookies > 0)
              ScaleTransition(
                scale: Tween(begin: 1.3, end: 1.0).animate(CurvedAnimation(parent: _bounce, curve: Curves.easeOutBack)),
                child: _img(GameArt.rice(widget.cookies)),
              ),
            if (_pulse != null)
              Positioned(
                left: -s * 0.1,
                top: -_h * 0.1,
                width: s * GameArt.glowRingScale,
                height: _h * GameArt.glowRingScale,
                child: IgnorePointer(
                  child: FadeTransition(opacity: Tween(begin: 0.45, end: 1.0).animate(_pulse!), child: _glow),
                ),
              ),
          ],
        );
      case CellState.opened:
        final alt = (widget.row + widget.col).isOdd;
        final fog = widget.fog;
        final n = fog ?? widget.number ?? 0;
        return AnimatedBuilder(
          animation: _reveal,
          builder: (context, child) {
            if (widget.sweep && _reveal.value < 1) return _sweepPop(_reveal.value, child!, closedTile);
            final t = _reveal.value, v = Curves.easeOut.transform(t);
            return Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                // 바닥은 통 튀어 자리 잡고, 덤불은 뽑히듯 들리며 사라진다.
                Transform.scale(scale: t == 1 ? 1 : 0.78 + 0.22 * Curves.easeOutBack.transform(t), child: child),
                if (v < 1)
                  Opacity(
                    opacity: 1 - v,
                    child: Transform.translate(
                      offset: Offset(0, -s * 0.22 * v),
                      child: Transform.scale(scale: 1 + 0.14 * v, child: closedTile),
                    ),
                  ),
              ],
            );
          },
          child: Stack(
            children: [
              alt ? _ground(GameArt.sandAt(1, 0), GameArt.hexSandAlt) : _ground(GameArt.sand, GameArt.hexSand),
              if (fog != null) _ground(GameArt.fog, GameArt.hexFog),
              if (n > 0)
                Positioned.fill(
                  child: Center(
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 200),
                      opacity: widget.dim ? 0.3 : 1,
                      child: AnimatedBuilder(
                        animation: Listenable.merge([_nudge, _bounce]),
                        builder:
                            (_, child) => Transform.scale(
                              scale: 1 + 0.2 * sin(pi * _nudge.value) + 0.35 * sin(pi * _bounce.value),
                              child: child,
                            ),
                        child: Text(
                          fog == null ? '$n' : '$n~${n + 1}',
                          style: TextStyle(
                            fontFamily: 'Jua',
                            fontSize: s * (fog == null ? 0.6 : 0.4),
                            height: 1.0,
                            color: sniffColor(n),
                            shadows: const [Shadow(color: Color(0x80FFF4DC), offset: Offset(0, 1.5))],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      case CellState.awake:
        final turnsGone = (MarmotGame.defaultTimerTurns - (widget.timer ?? MarmotGame.defaultTimerTurns)).clamp(0, 3);
        return Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            _ground(GameArt.awake, GameArt.hexAwake),
            AnimatedBuilder(
              animation: Listenable.merge([_wake, _hop]),
              builder: (context, child) {
                final w = Curves.elasticOut.transform(_wake.value.clamp(0.0, 1.0));
                final rise = (1 - w) * s * 0.55;
                final hop = -sin(pi * _hop.value) * s * 0.14;
                final shake = _wake.value < 1 ? sin(_wake.value * pi * 8) * s * 0.03 : 0.0;
                return Transform.translate(offset: Offset(shake, rise + hop), child: child);
              },
              child: AnimatedSlide(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOut,
                offset: Offset(widget.stepDir * turnsGone * 0.09, 0),
                child: _img(ArtAssets.peek(_sizeOf(widget.weight), PeekMood.alarmed)),
              ),
            ),
          ],
        );
      case CellState.calmed:
        return Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            _ground(GameArt.sand, GameArt.hexSand),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              child:
                  widget.eating
                      ? KeyedSubtree(
                        key: const ValueKey('eat'),
                        child: _img(ArtAssets.peek(_sizeOf(widget.weight), PeekMood.eating)),
                      )
                      : SizedBox(
                        key: const ValueKey('sleep'),
                        width: s,
                        height: s,
                        child: Center(
                          child: MarmotSprite(
                            size: _sizeOf(widget.weight),
                            pose: MarmotPose.sleeping,
                            height: s * 0.68,
                          ),
                        ),
                      ),
            ),
          ],
        );
      case CellState.fled:
        return _ground(GameArt.hole, GameArt.hexHole);
    }
  }
}

/// 쌀과자를 먹고 구멍 위에 나와 있는 마멋. 동작마다 따로 그린 프레임을 차례로 바꿔 끼운다.
/// 쉬기(숨쉬기·깜빡임) 사이사이에 오물오물 먹기 · 멀리 쳐다보기 · 벌렁 뒹굴기 중 하나를 한다.
/// 시간표는 칸마다 다른 씨앗(칸 위치)으로 정해 판 전체가 한꺼번에 똑같이 움직이지 않는다.
/// 모든 프레임의 배에 무게 숫자가 그려져 있다.
class _FedMarmot extends StatefulWidget {
  const _FedMarmot({
    required this.size,
    required this.weight,
    required this.seed,
    this.intro = false,
    this.cheer = false,
    this.cheerDelay = 0,
  });

  /// 모두 찾아 만세를 부르는 중. [cheerDelay]ms 뒤에 시작해 파도처럼 번진다.
  final bool cheer;
  final int cheerDelay;

  final double size;
  final int weight;
  final int seed;

  /// 방금 쌀과자를 받아 나온 참이면 만세 → 쌀과자 내려놓기 → 먹기로 시작한다.
  final bool intro;

  @override
  State<_FedMarmot> createState() => _FedMarmotState();
}

class _FedMarmotState extends State<_FedMarmot> {
  static const _acts = [MarmotActs.munch, MarmotActs.look, MarmotActs.roll];

  late final Random _rnd = Random(widget.seed);
  final List<MarmotBeat> _queue = [];
  Timer? _timer;
  String _frame = 'idle0';
  bool _resting = false;
  List<MarmotBeat>? _lastAct;
  bool _precached = false;

  MarmotSize get _kind => _sizeOf(widget.weight);

  @override
  void didUpdateWidget(_FedMarmot old) {
    super.didUpdateWidget(old);
    if (widget.cheer && !old.cheer) {
      _timer?.cancel();
      _queue.clear();
      _timer = Timer(Duration(milliseconds: widget.cheerDelay), _next);
    }
  }

  @override
  void initState() {
    super.initState();
    if (widget.intro) {
      _queue
        ..addAll(MarmotActs.intro)
        ..addAll(MarmotActs.munch);
      _lastAct = MarmotActs.munch;
    } else {
      // 판을 다시 그릴 때 모두 같은 순간에 움직이지 않게 쉬는 시간부터 칸마다 다르게
      _queueRest(extra: _rnd.nextInt(2400));
    }
    _next();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_precached) {
      _precached = true;
      for (final f in ArtAssets.fedFrames) {
        precacheImage(AssetImage(ArtAssets.fedFrame(_kind, f)), context);
      }
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// 숨쉬기(idle0·idle1 번갈아)와 가끔 깜빡임으로 몇 초 쉰다.
  void _queueRest({int extra = 0}) {
    var left = 1800 + _rnd.nextInt(3200) + extra;
    var up = _rnd.nextBool();
    while (left > 0) {
      if (_rnd.nextDouble() < 0.22) {
        _queue
          ..add(('blink', 140))
          ..add(('idle0', 120));
      }
      final d = 480 + _rnd.nextInt(160);
      _queue.add((up ? 'idle1' : 'idle0', d));
      up = !up;
      left -= d;
    }
    _resting = true;
  }

  void _queueAct() {
    final choices = _acts.where((a) => !identical(a, _lastAct)).toList();
    final act = choices[_rnd.nextInt(choices.length)];
    _queue.addAll(act);
    _lastAct = act;
    _resting = false;
  }

  void _next() {
    if (!mounted) return;
    if (_queue.isEmpty && widget.cheer) {
      _queue.addAll(const [('cheer1', 210), ('cheer0', 170)]);
    } else if (_queue.isEmpty) {
      _resting ? _queueAct() : _queueRest();
    }
    final (frame, ms) = _queue.removeAt(0);
    if (frame != _frame) setState(() => _frame = frame);
    _timer = Timer(Duration(milliseconds: ms), _next);
  }

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      ArtAssets.fedFrame(_kind, _frame),
      width: widget.size,
      height: widget.size,
      fit: BoxFit.fill,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
    );
  }
}

/// 머리 위 큰 남은 턴 숫자. 줄 때마다 크게 튀었다가 돌아온다.
class _TimerNumber extends StatelessWidget {
  const _TimerNumber({required this.value, required this.size});
  final int value;
  final double size;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      key: ValueKey(value),
      tween: Tween(begin: 1.7, end: 1.0),
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutBack,
      builder: (context, k, child) => Transform.scale(scale: k, child: child),
      child: FittedBox(
        child: Stack(
          alignment: Alignment.center,
          children: [
            Text(
              '$value',
              style: TextStyle(
                fontFamily: 'Jua',
                fontSize: 40,
                height: 1,
                foreground:
                    Paint()
                      ..style = PaintingStyle.stroke
                      ..strokeWidth = 9
                      ..strokeJoin = StrokeJoin.round
                      ..color = Palette.outline,
              ),
            ),
            Text(
              '$value',
              style: TextStyle(
                fontFamily: 'Jua',
                fontSize: 40,
                height: 1,
                foreground:
                    Paint()
                      ..style = PaintingStyle.stroke
                      ..strokeWidth = 4
                      ..strokeJoin = StrokeJoin.round
                      ..color = Palette.cream,
              ),
            ),
            Text(
              '$value',
              style: TextStyle(
                fontFamily: 'Jua',
                fontSize: 40,
                height: 1,
                color: value <= 1 ? Palette.heart : Palette.alarm,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 깜빡이는 노란 테(힌트·튜토리얼 칸 강조).
class PulseRing extends StatefulWidget {
  const PulseRing({super.key, this.color = Palette.riceCracker, this.image = GameArt.glowRing});
  final Color color;

  /// 칸 모양에 맞는 빛 테 그림.
  final String image;

  @override
  State<PulseRing> createState() => _PulseRingState();
}

class _PulseRingState extends State<PulseRing> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 700))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween(begin: 0.55, end: 1.0).animate(_c),
      child: ScaleTransition(
        scale: Tween(begin: 0.97, end: 1.03).animate(_c),
        child: Image.asset(widget.image, fit: BoxFit.fill, gaplessPlayback: true),
      ),
    );
  }
}

/// 도망: 마멋이 가까운 판 가장자리 쪽으로 달려 나간다.
class _FleeRunner extends StatefulWidget {
  const _FleeRunner({
    super.key,
    required this.weight,
    required this.cell,
    required this.right,
    required this.boardWidth,
  });
  final int weight;

  /// 떠나는 칸의 자리.
  final Rect cell;

  /// 오른쪽으로 달리는지.
  final bool right;
  final double boardWidth;

  @override
  State<_FleeRunner> createState() => _FleeRunnerState();
}

class _FleeRunnerState extends State<_FleeRunner> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000))..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cell = widget.cell, right = widget.right;
    final cs = cell.width;
    final distance = (right ? widget.boardWidth - cell.left : cell.right) + cs;
    final h = cs * 0.95;
    final w = h * ArtAssets.walkAspect;
    return Positioned(
      left: cell.left + (cs - w) / 2,
      top: cell.center.dy + cs / 2 - h,
      width: w,
      height: h,
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = Curves.easeIn.transform(_c.value);
            // 한 장에 65ms씩, 발을 재게 놀리며 달아난다.
            final frame = _c.value * _c.duration!.inMilliseconds ~/ 65;
            final bob = -sin(_c.value * pi * 10).abs() * cs * 0.07;
            return Opacity(
              opacity: (1 - (_c.value - 0.7).clamp(0.0, 0.3) / 0.3),
              child: Transform.translate(
                offset: Offset((right ? 1 : -1) * distance * t, bob - cs * 0.15 * sin(_c.value * pi)),
                child: Transform.flip(
                  flipX: !right,
                  child: Image.asset(
                    ArtAssets.walk(_sizeOf(widget.weight), frame),
                    height: h,
                    gaplessPlayback: true,
                    filterQuality: FilterQuality.medium,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// 칸 하나의 누르기: 짧게 톡 → [onTap], [kCellLongPress] 이상 → [onLongPress].
/// 그 사이(길게 누르려다 일찍 뗀 경우)는 아무것도 하지 않는다.
class _CellPress extends StatefulWidget {
  const _CellPress({
    required this.label,
    required this.onTap,
    required this.onLongPress,
    required this.child,
    this.pressable = true,
    this.hex = false,
  });

  /// 화면 읽기용 이름([cellLabel]).
  final String label;

  /// 육각형 칸이면 육각형 안쪽만 누를 수 있다(감싼 사각형의 귀퉁이는 이웃 칸 자리와 겹친다).
  final bool hex;

  /// 누르는 동안 칸이 살짝 눌려 보일지(닫힌 칸만).
  final bool pressable;

  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final Widget child;

  @override
  State<_CellPress> createState() => _CellPressState();
}

class _CellPressState extends State<_CellPress> {
  // 누른 뒤 [kCellTapMax]가 지나면 참: 그 뒤에 떼면 "톡"으로 치지 않는다.
  Timer? _tapWindow;
  bool _tooLong = false;
  bool _down = false;

  void _setDown(bool v) {
    if (_down != v && mounted) setState(() => _down = v);
  }

  @override
  void dispose() {
    _tapWindow?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final press = RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      gestures: {
        TapGestureRecognizer: GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
          TapGestureRecognizer.new,
          (r) =>
              r.onTap = () {
                if (!_tooLong) widget.onTap();
              },
        ),
        LongPressGestureRecognizer: GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
          () => LongPressGestureRecognizer(duration: kCellLongPress),
          (r) => r.onLongPress = widget.onLongPress,
        ),
      },
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) {
          _tooLong = false;
          if (widget.pressable) _setDown(true);
          _tapWindow?.cancel();
          _tapWindow = Timer(kCellTapMax, () => _tooLong = true);
        },
        onPointerUp: (_) => _setDown(false),
        onPointerCancel: (_) => _setDown(false),
        child: AnimatedScale(
          scale: _down && widget.pressable ? 0.9 : 1,
          duration: const Duration(milliseconds: 80),
          child: widget.child,
        ),
      ),
    );
    return Semantics(
      container: true,
      excludeSemantics: true,
      button: widget.pressable,
      label: widget.label,
      onTap: widget.onTap,
      onLongPress: widget.pressable ? widget.onLongPress : null,
      onLongPressHint: widget.pressable ? '쌀과자 놓기' : null,
      child: widget.hex ? _HexHitArea(child: press) : press,
    );
  }
}

/// 감싼 사각형 안에서 꼭짓점이 위로 선 육각형 부분만 눌리게 한다.
class _HexHitArea extends SingleChildRenderObjectWidget {
  const _HexHitArea({required super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderHexHitArea();
}

class _RenderHexHitArea extends RenderProxyBox {
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    // 가운데에서 벗어난 정도(0~1). 옆변은 dx = 1, 비스듬한 변은 dy = 1 − dx / 2.
    final dx = (position.dx / size.width * 2 - 1).abs(), dy = (position.dy / size.height * 2 - 1).abs();
    if (dx > 1 || dy > 1 - dx / 2) return false;
    return super.hitTest(result, position: position);
  }
}
