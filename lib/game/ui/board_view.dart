import 'dart:async';
import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../app/palette.dart';
import '../../art/art_assets.dart';
import '../../art/marmot_sprite.dart';
import '../../services/save_service.dart';
import '../engine/engine.dart';
import 'game_art.dart';
import 'game_controller.dart';

/// 칸 기준 크기(pt). 판은 항상 화면에 통째로 맞추므로 큰 판은 이보다 작아질 수 있다.
const double kMinCellSize = 44;
const double kMaxCellSize = 72;

/// 쌀과자 메뉴를 띄우는 길게 누르기 시간(기본 500ms의 2/3).
const Duration kCellLongPress = Duration(milliseconds: 333);

/// 이보다 짧게 눌렀다 뗐을 때만 칸을 연다(메뉴를 띄우려다 일찍 뗀 경우는 무시).
const Duration kCellTapMax = Duration(milliseconds: 200);

/// 판 둘레 나무 틀 여백.
const EdgeInsets kSlabPadding = GameArt.boardPadding;

/// 게임 화면이 판의 칸 위치를 알아낼 때 쓰는 손잡이.
class BoardHandle {
  final GlobalKey gridKey = GlobalKey();
  double cellSize = kMinCellSize;
  int cols = 1;

  /// 칸의 화면(전역) 좌표 사각형. 아직 안 그려졌으면 null.
  Rect? globalRectOf(int cell) {
    final box = gridKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.attached) return null;
    final col = cell % cols, row = cell ~/ cols;
    final a = box.localToGlobal(Offset(col * cellSize, row * cellSize));
    final b = box.localToGlobal(Offset((col + 1) * cellSize, (row + 1) * cellSize));
    return Rect.fromPoints(a, b);
  }
}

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

class _BoardViewState extends State<BoardView> {
  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return LayoutBuilder(
      builder: (context, box) {
        // 판은 잘리지 않게 항상 주어진 칸에 통째로 맞춘다(큰 판은 칸이 작아진다).
        final availW = box.maxWidth - kSlabPadding.horizontal;
        final availH = box.maxHeight - kSlabPadding.vertical;
        final fit = min(availW / c.cols, availH / c.rows);
        final cs = max(1.0, min(fit, kMaxCellSize).floorToDouble());
        widget.handle
          ..cellSize = cs
          ..cols = c.cols;
        return Center(
          child: _Board(
            controller: c,
            handle: widget.handle,
            cs: cs,
            onTap: widget.onTap,
            onLongPress: widget.onLongPress,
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
  });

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
    return SizedBox(
      width: c.cols * cs + kSlabPadding.horizontal,
      height: c.rows * cs + kSlabPadding.vertical,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Image.asset(
              GameArt.boardFrame,
              centerSlice: GameArt.boardFrameSlice,
              fit: BoxFit.fill,
              gaplessPlayback: true,
            ),
          ),
          ..._decorations(c.cols * cs + kSlabPadding.horizontal, c.rows * cs + kSlabPadding.vertical),
          Positioned(
            left: kSlabPadding.left,
            top: kSlabPadding.top,
            width: c.cols * cs,
            height: c.rows * cs,
            child: Stack(
              key: handle.gridKey,
              clipBehavior: Clip.none,
              children: [
                for (var i = 0; i < c.cellCount; i++)
                  Positioned(
                    left: (i % c.cols) * cs,
                    top: (i ~/ c.cols) * cs,
                    width: cs,
                    height: cs,
                    child: _CellPress(
                      onTap: () => onTap(i),
                      onLongPress: () => onLongPress(i),
                      child: CellTile(
                        key: ValueKey(i),
                        row: i ~/ c.cols,
                        col: i % c.cols,
                        size: cs,
                        state: c.stateAt(i),
                        cookies: c.cookiesAt(i),
                        number: c.numberAt(i),
                        dim: dim && c.remainingAt(i) == 0,
                        weight: c.weightAt(i),
                        timer: c.timerAt(i),
                        isStart: start == i,
                        eating: c.eating.contains(i),
                        fed: c.isFedAt(i),
                        revealDelay: c.revealOrder[i] ?? 0,
                        stepDir: (i % c.cols) < c.cols / 2 ? -1 : 1,
                      ),
                    ),
                  ),
                // 깨어난 마멋 머리 위 남은 턴.
                for (final e in c.timers.entries)
                  Positioned(
                    left: (e.key % c.cols) * cs + cs * 0.42,
                    top: (e.key ~/ c.cols) * cs - cs * 0.42,
                    width: cs * 0.7,
                    height: cs * 0.7,
                    child: IgnorePointer(child: _TimerNumber(value: e.value, size: cs)),
                  ),
                if (hint != null)
                  Positioned(
                    left: (hint.cell % c.cols) * cs - cs * 0.1,
                    top: (hint.cell ~/ c.cols) * cs - cs * 0.1,
                    width: cs * GameArt.glowRingScale,
                    height: cs * GameArt.glowRingScale,
                    child: const IgnorePointer(child: PulseRing()),
                  ),
                for (final f in c.flees) _FleeRunner(key: ValueKey('flee${f.id}'), fx: f, cs: cs, cols: c.cols),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 판 모서리 장식(새싹·버섯·클로버·잔디). 판 밖으로 살짝 걸친다.
List<Widget> _decorations(double w, double h) {
  Widget deco(String a, double height) => IgnorePointer(child: Image.asset(a, height: height, gaplessPlayback: true));
  return [
    Positioned(left: 2, top: -26, child: deco(GameArt.decoSprout, 32)),
    Positioned(left: 30, top: -14, child: deco(GameArt.decoSprout, 20)),
    Positioned(right: -6, top: -30, child: deco(GameArt.decoMushrooms, 36)),
    Positioned(left: -12, bottom: 10, child: deco(GameArt.decoMushrooms, 22)),
    Positioned(right: -10, bottom: -8, child: deco(GameArt.decoClover, 28)),
    Positioned(left: 18, bottom: -10, child: deco(GameArt.decoGrass, 16)),
    Positioned(left: w * 0.55, bottom: -10, child: deco(GameArt.decoGrass, 14)),
    Positioned(left: 4, bottom: -48, child: deco(GameArt.decoDandelion, 34)),
    Positioned(left: 34, bottom: -40, child: deco(GameArt.decoDandelion, 24)),
    Positioned(left: w * 0.62, bottom: -46, child: deco(GameArt.decoDandelion, 28)),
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
    required this.dim,
    required this.weight,
    required this.timer,
    required this.isStart,
    required this.eating,
    this.fed = false,
    required this.revealDelay,
    required this.stepDir,
  });

  final int row;
  final int col;
  final double size;
  final CellState state;
  final int cookies;
  final int? number;
  final bool dim;
  final int weight;
  final int? timer;
  final bool isStart;
  final bool eating;

  /// 숫자로 확정돼 마멋이 나와 쌀과자를 먹은 닫힌 칸.
  final bool fed;
  final int revealDelay;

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
  AnimationController? _pulse;

  @override
  void initState() {
    super.initState();
    // 늦은 초기화를 dispose에서 처음 건드리지 않도록 미리 만든다.
    for (final c in [_reveal, _wake, _hop, _bounce]) {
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
  }

  @override
  void dispose() {
    _reveal.dispose();
    _wake.dispose();
    _hop.dispose();
    _bounce.dispose();
    _pulse?.dispose();
    super.dispose();
  }

  Widget _img(String path) => Image.asset(
    path,
    width: widget.size,
    height: widget.size,
    fit: BoxFit.fill,
    gaplessPlayback: true,
    filterQuality: FilterQuality.medium,
  );

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    final closedTile = _img(GameArt.bushAt(widget.row, widget.col));
    switch (widget.state) {
      case CellState.closed when widget.fed:
        return Stack(
          clipBehavior: Clip.none,
          children: [
            // 잔디 뚜껑 없이 흙구멍만 두고, 쌀과자를 쥔 마멋(쥔 개수 = 무게)이 솟아오른다.
            _img(GameArt.hole),
            AnimatedBuilder(
              animation: _wake,
              builder: (context, child) {
                final w = Curves.easeOutBack.transform(_wake.value.clamp(0.0, 1.0));
                return Transform.translate(
                  offset: Offset(0, (1 - w) * s * 0.5),
                  child: Transform.scale(scale: widget.eating ? 1.08 : 1.0, alignment: Alignment.bottomCenter, child: child),
                );
              },
              child: _FedMarmot(
                size: s,
                weight: widget.weight,
                seed: widget.row * 7919 + widget.col * 104729 + widget.weight,
              ),
            ),
          ],
        );
      case CellState.closed:
        return Stack(
          clipBehavior: Clip.none,
          children: [
            closedTile,
            if (widget.cookies > 0)
              ScaleTransition(
                scale: Tween(begin: 1.3, end: 1.0).animate(CurvedAnimation(parent: _bounce, curve: Curves.easeOutBack)),
                child: _img(GameArt.rice(widget.cookies)),
              ),
            if (_pulse != null)
              Positioned(
                left: -s * 0.1,
                top: -s * 0.1,
                width: s * GameArt.glowRingScale,
                height: s * GameArt.glowRingScale,
                child: IgnorePointer(
                  child: FadeTransition(
                    opacity: Tween(begin: 0.45, end: 1.0).animate(_pulse!),
                    child: Image.asset(GameArt.glowRing, gaplessPlayback: true),
                  ),
                ),
              ),
          ],
        );
      case CellState.opened:
        final alt = (widget.row + widget.col).isOdd;
        final n = widget.number ?? 0;
        return AnimatedBuilder(
          animation: _reveal,
          builder: (context, child) {
            final v = Curves.easeOut.transform(_reveal.value);
            return Stack(
              clipBehavior: Clip.none,
              children: [
                child!,
                if (v < 1) Opacity(opacity: 1 - v, child: Transform.scale(scale: 1 - 0.35 * v, child: closedTile)),
              ],
            );
          },
          child: Stack(
            children: [
              _img(alt ? GameArt.sandAt(1, 0) : GameArt.sand),
              if (n > 0)
                Positioned.fill(
                  child: Center(
                    child: AnimatedOpacity(
                      duration: const Duration(milliseconds: 200),
                      opacity: widget.dim ? 0.3 : 1,
                      child: Text(
                        '$n',
                        style: TextStyle(
                          fontFamily: 'Jua',
                          fontSize: s * 0.6,
                          height: 1.0,
                          color: sniffColor(n),
                          shadows: const [Shadow(color: Color(0x80FFF4DC), offset: Offset(0, 1.5))],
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
          clipBehavior: Clip.none,
          children: [
            _img(GameArt.awake),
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
          clipBehavior: Clip.none,
          children: [
            _img(GameArt.sand),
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
        return _img(GameArt.hole);
    }
  }
}

/// 먹은 마멋 한 동작: 숨쉬기(쉼) · 오물오물 · 멀리 쳐다보기 · 벌렁 눕기.
enum _FedAct { rest, munch, look, lie }

class _FedSeg {
  const _FedSeg(this.act, this.start, this.dur);
  final _FedAct act;
  final double start;
  final double dur;
}

/// 쌀과자를 먹고 구멍 위에 나와 있는 마멋. 칸마다 다른 시간표(씨앗 = 칸 위치)로
/// 몇 초씩 쉬다가 동작을 바꿔, 판 전체가 한꺼번에 똑같이 움직이지 않는다.
/// 어느 동작에서도 배의 무게 숫자는 그림에 그대로 보인다(누운 그림은 숫자를 똑바로 다시 쓴 별도 그림).
class _FedMarmot extends StatefulWidget {
  const _FedMarmot({required this.size, required this.weight, required this.seed});

  final double size;
  final int weight;
  final int seed;

  @override
  State<_FedMarmot> createState() => _FedMarmotState();
}

class _FedMarmotState extends State<_FedMarmot> with SingleTickerProviderStateMixin {
  late final List<_FedSeg> _plan;
  late final double _total;
  late final AnimationController _c;

  static const _dur = {_FedAct.munch: 1.8, _FedAct.look: 2.6, _FedAct.lie: 3.6};

  @override
  void initState() {
    super.initState();
    final rnd = Random(widget.seed);
    final plan = <_FedSeg>[];
    var t = 0.0;
    void add(_FedAct a, double d) {
      plan.add(_FedSeg(a, t, d));
      t += d;
    }

    // 나오자마자 한 번 오물오물(칸마다 살짝 다른 박자), 그다음은 무작위로 돌린다.
    add(_FedAct.rest, 0.5 + rnd.nextDouble() * 0.6);
    add(_FedAct.munch, _dur[_FedAct.munch]!);
    var last = _FedAct.munch;
    for (var i = 0; i < 7; i++) {
      add(_FedAct.rest, 1.8 + rnd.nextDouble() * 3.4);
      final choices = [_FedAct.munch, _FedAct.look, _FedAct.lie]..remove(last);
      last = choices[rnd.nextInt(choices.length)];
      add(last, _dur[last]! * (0.85 + rnd.nextDouble() * 0.3));
    }
    add(_FedAct.rest, 1.5 + rnd.nextDouble() * 2);
    _plan = plan;
    _total = t;
    _c = AnimationController(vsync: this, duration: Duration(milliseconds: (t * 1000).round()))..repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _img(String path) => Image.asset(
    path,
    width: widget.size,
    height: widget.size,
    fit: BoxFit.fill,
    gaplessPlayback: true,
    filterQuality: FilterQuality.medium,
  );

  /// 0→1→0 사다리꼴(들어가기·머물기·나오기). e는 들어가고 나오는 비율.
  static double _hold(double p, double e) =>
      Curves.easeInOut.transform(p < e ? p / e : (p > 1 - e ? (1 - p) / e : 1.0).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    final size = _sizeOf(widget.weight);
    final stand = _img(ArtAssets.fed(size));
    final lie = _img(ArtAssets.fedLie(size));
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final now = _c.value * _total;
        final seg = _plan.lastWhere((g) => g.start <= now, orElse: () => _plan.first);
        final p = ((now - seg.start) / seg.dur).clamp(0.0, 1.0);
        // 늘 깔리는 숨쉬기(칸마다 박자가 다름)
        final breathe = sin((now + widget.seed % 97 * 0.1) * 2 * pi / 1.7);
        var sx = 1.0 - 0.008 * breathe;
        var sy = 1.0 + 0.015 * breathe;
        var dy = 0.0;
        var rot = 0.0;
        var lieMix = 0.0;
        switch (seg.act) {
          case _FedAct.rest:
            break;
          case _FedAct.munch:
            // 볼을 오물오물: 빠르게 눌렸다 펴지고 고개를 살짝 끄덕
            final k = _hold(p, 0.12);
            final chew = sin(p * seg.dur * 2 * pi * 4.2).abs();
            sy *= 1 - 0.06 * chew * k;
            sx *= 1 + 0.035 * chew * k;
            rot = 0.04 * sin(p * seg.dur * 2 * pi * 2.1) * k;
          case _FedAct.look:
            // 발끝으로 서서 길게 늘어난 뒤 왼쪽·오른쪽을 차례로 멀리 바라본다
            final k = _hold(p, 0.2);
            sy *= 1 + 0.07 * k;
            sx *= 1 - 0.03 * k;
            dy = -s * 0.04 * k;
            rot = -0.13 * sin(p * 2 * pi) * k;
          case _FedAct.lie:
            // 벌렁 누워(그림을 바꿔 끼움) 좌우로 데굴데굴 흔든다
            final k = _hold(p, 0.14);
            lieMix = k;
            rot = 0.07 * sin(p * seg.dur * 2 * pi * 0.9) * k;
        }
        Widget pose(Widget child, double r) => Transform(
          alignment: Alignment.bottomCenter,
          transform: Matrix4.identity()
            ..translate(0.0, dy)
            ..rotateZ(r)
            ..scale(sx, sy),
          child: child,
        );
        return Stack(
          clipBehavior: Clip.none,
          children: [
            if (lieMix < 1)
              Opacity(opacity: 1 - lieMix, child: pose(stand, rot + lieMix * 0.9)),
            if (lieMix > 0)
              Opacity(opacity: lieMix, child: pose(lie, rot - (1 - lieMix) * 0.9)),
          ],
        );
      },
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
  const PulseRing({super.key, this.color = Palette.riceCracker});
  final Color color;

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
        child: Image.asset(GameArt.glowRing, fit: BoxFit.fill, gaplessPlayback: true),
      ),
    );
  }
}

/// 도망: 마멋이 가까운 판 가장자리 쪽으로 달려 나간다.
class _FleeRunner extends StatefulWidget {
  const _FleeRunner({super.key, required this.fx, required this.cs, required this.cols});
  final FleeFx fx;
  final double cs;
  final int cols;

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
    final cs = widget.cs;
    final col = widget.fx.cell % widget.cols;
    final row = widget.fx.cell ~/ widget.cols;
    final right = col >= widget.cols / 2;
    final distance = (right ? (widget.cols - col) : (col + 1)) * cs + cs;
    final h = cs * 0.95;
    final w = h * ArtAssets.marmotAspect(MarmotPose.fleeing);
    return Positioned(
      left: col * cs + (cs - w) / 2,
      top: row * cs + cs - h,
      width: w,
      height: h,
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, child) {
            final t = Curves.easeIn.transform(_c.value);
            final bob = -sin(_c.value * pi * 10).abs() * cs * 0.12;
            return Opacity(
              opacity: (1 - (_c.value - 0.7).clamp(0.0, 0.3) / 0.3),
              child: Transform.translate(
                offset: Offset((right ? 1 : -1) * distance * t, bob - cs * 0.15 * sin(_c.value * pi)),
                child: child,
              ),
            );
          },
          child: Transform.flip(
            flipX: !right,
            child: MarmotSprite(size: _sizeOf(widget.fx.weight), pose: MarmotPose.fleeing, height: h),
          ),
        ),
      ),
    );
  }
}


/// 칸 하나의 누르기: 짧게 톡 → [onTap], [kCellLongPress] 이상 → [onLongPress].
/// 그 사이(길게 누르려다 일찍 뗀 경우)는 아무것도 하지 않는다.
class _CellPress extends StatefulWidget {
  const _CellPress({required this.onTap, required this.onLongPress, required this.child});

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

  @override
  void dispose() {
    _tapWindow?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RawGestureDetector(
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
          _tapWindow?.cancel();
          _tapWindow = Timer(kCellTapMax, () => _tooLong = true);
        },
        child: widget.child,
      ),
    );
  }
}
