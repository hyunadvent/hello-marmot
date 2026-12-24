import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../app/widgets/breathing.dart';
import '../art/art_assets.dart';
import '../art/marmot_acts.dart';
import '../art/marmot_sprite.dart';

/// 굴 안을 돌아다니는 마멋 한 마리. 방 그림(390×480) 위의 [Stack] 바로 아래에 둔다.
/// 쉬기 사이사이에 먹기 · 둘러보기 · 뒹굴기 · 걷기 중 하나를 하고, [canSleep]이면 침대에서 낮잠도 잔다.
/// [cook]이면 화덕 옆에서 쌀과자를 구워 쟁반에 담아 나르고, [snackX]에 간식이 놓이면 다가가 먹는다.
/// [cheer] 값이 바뀌거나 직접 누르면 만세를 한다.
class BurrowMarmot extends StatefulWidget {
  const BurrowMarmot({
    super.key,
    required this.weight,
    required this.startX,
    required this.floorY,
    this.cheer = 0,
    this.canSleep = false,
    this.bedY = 334,
    this.cook = false,
    this.hasStove = false,
    this.snackX,
    this.onServe,
    this.onMoved,
    this.onTap,
  });

  final int weight;
  final double startX;

  /// 발이 닿는 높이.
  final double floorY;
  final int cheer;
  final bool canSleep;

  /// 침대에 누웠을 때 몸이 닿는 높이.
  final double bedY;

  /// 부엌에서 쌀과자를 굽고 나르는 마멋인지.
  final bool cook;

  /// 화덕이 놓였는지. 없으면 굽지 않고 간식만 나른다.
  final bool hasStove;

  /// 바닥에 놓인 간식 쟁반의 가운데 x(없으면 null).
  final double? snackX;

  /// 쟁반을 내려놓은 자리의 x를 알린다.
  final ValueChanged<double>? onServe;

  /// 자리를 옮길 때마다 가운데 x(말풍선이 따라가게).
  final ValueChanged<double>? onMoved;
  final VoidCallback? onTap;

  static const frame = 112.0;
  static const bedX = 104.0;

  /// 화덕 오른쪽, 팬이 화덕을 보는 자리.
  static const stoveX = 158.0;

  static String asset(int weight, String name) =>
      'assets/images/burrow/m_${MarmotSize.fromWeight(weight).name}_$name.webp';

  @override
  State<BurrowMarmot> createState() => _BurrowMarmotState();
}

enum _Act { munch, look, roll, walk, sleep, bake }

class _BurrowMarmotState extends State<BurrowMarmot> {
  static const _minX = 62.0, _maxX = 328.0;
  static const _step = Duration(milliseconds: 160);
  static const _carryStep = Duration(milliseconds: 150);
  static const List<MarmotBeat> _cheer = [
    ('cheer0', 170),
    ('cheer1', 190),
    ('cheer0', 170),
    ('cheer1', 190),
    ('cheer0', 170),
    ('cheer1', 420),
  ];

  late final Random _rnd = Random(widget.weight * 31 + DateTime.now().millisecond);
  final List<MarmotBeat> _queue = [];
  Timer? _timer;
  late double _x = widget.startX;
  double? _goal; // 걸어가는 중이면 가려는 곳
  int _walkFrame = 0;
  bool _left = false;
  bool _inBed = false;
  bool _carrying = false;

  /// 걸어가 닿은 뒤에 할 일.
  VoidCallback? _arrive;

  /// 다음에 다가가 먹을 간식 자리.
  double? _snack;
  bool _still = false;
  bool _started = false;
  String _frame = 'idle0';
  _Act? _last;

  /// 줄 선 프레임을 다 보여 준 뒤에 할 일.
  VoidCallback? _then;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    if (_started) return;
    _started = true;
    for (final f in [...ArtAssets.fedFrames, if (widget.cook) ...MarmotActs.kitchenFrames]) {
      if (f != 'place') precacheImage(AssetImage(BurrowMarmot.asset(widget.weight, f)), context);
    }
    if (_still) return;
    _rest(_rnd.nextInt(1200));
    _next();
  }

  @override
  void didUpdateWidget(BurrowMarmot old) {
    super.didUpdateWidget(old);
    if (widget.snackX != old.snackX && !widget.cook) _snack = widget.snackX;
    if (widget.cheer != old.cheer) _startCheer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startCheer() {
    if (_still) return;
    _timer?.cancel();
    _queue
      ..clear()
      ..addAll(_cheer);
    _goal = null;
    _inBed = _carrying = false;
    _arrive = _then = null;
    _last = null;
    _next();
  }

  void _rest([int extra = 0]) {
    var left = 1200 + _rnd.nextInt(2400) + extra;
    while (left > 0) {
      if (_rnd.nextDouble() < 0.25) _queue.add(('blink', 140));
      _queue
        ..add(('idle0', 500))
        ..add(('idle1', 500));
      left -= 1000;
    }
  }

  void _pick() {
    // 걷기를 가장 자주, 낮잠은 침대가 있을 때만.
    // 요리사는 굽기를 가장 자주 한다.
    final acts = [
      _Act.walk,
      _Act.walk,
      _Act.munch,
      _Act.look,
      _Act.roll,
      if (widget.canSleep) _Act.sleep,
      if (widget.cook) ...[_Act.bake, _Act.bake, _Act.bake],
    ]..removeWhere((a) => a == _last);
    // 부엌에 들어서면 먼저 굽는 모습부터 보여 준다.
    final act = widget.cook && _last == null ? _Act.bake : acts[_rnd.nextInt(acts.length)];
    _last = act;
    switch (act) {
      case _Act.munch:
        _queue.addAll(MarmotActs.munch.where((b) => b.$1 != 'place'));
      case _Act.look:
        _queue.addAll(MarmotActs.look);
      case _Act.roll:
        _queue.addAll(MarmotActs.roll);
      case _Act.walk:
        var to = _minX + _rnd.nextDouble() * (_maxX - _minX);
        if ((to - _x).abs() < 60) to = _x > (_minX + _maxX) / 2 ? _x - 90 : _x + 90;
        _goal = to.clamp(_minX, _maxX);
      case _Act.sleep:
        _goTo(BurrowMarmot.bedX, _lieDown);
      case _Act.bake:
        _goTo(BurrowMarmot.stoveX, () {
          if (widget.hasStove) _queue.addAll(MarmotActs.bake);
          _queue.addAll(MarmotActs.lift);
          _then = _carry;
        });
    }
  }

  /// 걸어간 뒤 [then]을 한다.
  void _goTo(double x, VoidCallback then) {
    _goal = x.clamp(_minX, _maxX);
    _arrive = then;
  }

  /// 폴짝 올라가 옆으로 누웠다가 잠든다.
  void _lieDown() {
    _inBed = true;
    _queue.addAll(const [('r_crouch', 420), ('r_side0', 900), ('r_side1', 7000), ('r_side0', 700)]);
  }

  /// 구운 쌀과자를 쟁반에 담아 반대쪽으로 나른다.
  void _carry() {
    _carrying = true;
    _goTo(230 + _rnd.nextDouble() * 36, () {
      _carrying = false;
      _queue.addAll(MarmotActs.offer);
      _then = () {
        widget.onServe?.call(_x);
        _queue.addAll(MarmotActs.proud);
        // 쟁반이 보이게 옆으로 비켜섰다가 같이 먹는다.
        _then = () => _eatAt(_x);
      };
    });
  }

  /// 간식 옆으로 가서 두 번 먹는다. 요리사는 오른쪽, 손님은 왼쪽에 선다.
  void _eatAt(double x) {
    final to = x + (widget.cook ? 58 : -58);
    _goTo(to, () {
      for (var i = 0; i < 2; i++) {
        _queue.addAll(MarmotActs.munch.where((b) => b.$1 != 'place'));
      }
    });
  }

  void _next() {
    if (!mounted) return;
    final goal = _goal;
    if (goal != null) {
      _walk(goal);
      return;
    }
    if (_queue.isEmpty) {
      final then = _then;
      if (then != null) {
        _then = null;
        then();
      } else if (_inBed) {
        // 다 자고 바닥으로 내려온다.
        setState(() => _inBed = false);
        _queue.add(const ('r_crouch', 420));
        _rest();
      } else if (_snack case final x?) {
        _snack = null;
        _eatAt(x);
      } else {
        _last == null || _rnd.nextBool() ? _pick() : _rest();
      }
      _next();
      return;
    }
    final (frame, ms) = _queue.removeAt(0);
    if (frame != _frame) setState(() => _frame = frame);
    _timer = Timer(Duration(milliseconds: ms), _next);
  }

  void _walk(double goal) {
    final d = goal - _x;
    if (d.abs() < 1) {
      _goal = null;
      final then = _arrive;
      _arrive = null;
      then == null ? _rest() : setState(then);
      _next();
      return;
    }
    // 쟁반을 들면 뒤뚱뒤뚱 천천히.
    final step = _carrying ? 5.0 : 7.0;
    setState(() {
      _left = d < 0;
      _walkFrame++;
      _x += d.abs() < step ? d : step * d.sign;
    });
    widget.onMoved?.call(_x);
    _timer = Timer(_carrying ? _carryStep : _step, _next);
  }

  @override
  Widget build(BuildContext context) {
    const size = BurrowMarmot.frame;
    final kind = MarmotSize.fromWeight(widget.weight);
    final walking = _goal != null;
    final Widget body;
    if (walking && !_carrying) {
      // 걷기 그림은 옆모습이라 캔버스가 다르다. 선 키에 맞춰 발밑을 맞춘다.
      const h = 98.0;
      body = OverflowBox(
        minWidth: 0,
        minHeight: 0,
        maxWidth: h * ArtAssets.walkAspect,
        maxHeight: h,
        alignment: Alignment.bottomCenter,
        child: Transform.flip(
          flipX: _left,
          child: Image.asset(
            ArtAssets.walk(kind, _walkFrame),
            height: h,
            fit: BoxFit.contain,
            alignment: Alignment.bottomCenter,
            gaplessPlayback: true,
          ),
        ),
      );
    } else {
      // 베개가 왼쪽이라 침대에서는 머리가 왼쪽으로 가게 뒤집는다.
      body = Transform.flip(
        // 쟁반 든 그림은 왼쪽을 본다.
        flipX: _inBed || (_carrying && !_left),
        child: Image.asset(
          BurrowMarmot.asset(widget.weight, _carrying ? MarmotActs.carry[_walkFrame % MarmotActs.carry.length] : _frame),
          width: size,
          height: size,
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium,
        ),
      );
    }
    final asleep = _inBed && _frame == 'r_side1';
    return AnimatedPositioned(
      duration: walking ? (_carrying ? _carryStep : _step) : const Duration(milliseconds: 360),
      curve: walking ? Curves.linear : Curves.easeOutCubic,
      left: _x - size / 2,
      top: (_inBed ? widget.bedY : widget.floorY) - size,
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(child: IgnorePointer(child: asleep ? Breathing(amount: 0.03, child: body) : body)),
          if (asleep) const Positioned(left: 14, top: 30, child: IgnorePointer(child: _Zzz())),
          // 몸 둘레만 눌린다(빈 구석은 뒤쪽 가구가 받는다).
          Positioned(
            left: 26,
            right: 26,
            top: (walking && !_carrying) || _inBed ? 52 : 28,
            bottom: 0,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                _startCheer();
                widget.onTap?.call();
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// 잠든 마멋 위로 떠오르는 글자.
class _Zzz extends StatefulWidget {
  const _Zzz();

  @override
  State<_Zzz> createState() => _ZzzState();
}

class _ZzzState extends State<_Zzz> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 30,
      height: 40,
      child: AnimatedBuilder(
        animation: _c,
        builder:
            (_, __) => Stack(
              clipBehavior: Clip.none,
              children: [
                for (var i = 0; i < 3; i++)
                  () {
                    final t = (_c.value + i / 3) % 1;
                    return Positioned(
                      left: 4 + 14 * t + 3 * sin(t * 2 * pi),
                      top: 26 - 32 * t,
                      child: Opacity(
                        opacity: sin(t * pi),
                        child: Text(
                          'Z',
                          style: TextStyle(
                            fontFamily: 'Jua',
                            fontSize: 11 + 8 * t,
                            height: 1,
                            color: Colors.white,
                            shadows: const [Shadow(color: Color(0xAA5E3E26), offset: Offset(0, 1.2), blurRadius: 1)],
                          ),
                        ),
                      ),
                    );
                  }(),
              ],
            ),
      ),
    );
  }
}
