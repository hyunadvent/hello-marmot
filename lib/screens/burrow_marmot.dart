import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../app/widgets/breathing.dart';
import '../art/art_assets.dart';
import '../art/marmot_acts.dart';
import '../art/marmot_sprite.dart';

/// 굴 안을 돌아다니는 마멋 한 마리. 방 그림(390×480) 위의 [Stack] 바로 아래에 둔다.
/// 쉬기 사이사이에 먹기 · 둘러보기 · 뒹굴기 · 걷기 중 하나를 하고, [canSleep]이면 침대에서 낮잠도 잔다.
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

  /// 자리를 옮길 때마다 가운데 x(말풍선이 따라가게).
  final ValueChanged<double>? onMoved;
  final VoidCallback? onTap;

  static const frame = 112.0;
  static const bedX = 104.0;

  static String asset(int weight, String name) =>
      'assets/images/burrow/m_${MarmotSize.fromWeight(weight).name}_$name.webp';

  @override
  State<BurrowMarmot> createState() => _BurrowMarmotState();
}

enum _Act { munch, look, roll, walk, sleep }

class _BurrowMarmotState extends State<BurrowMarmot> {
  static const _minX = 62.0, _maxX = 328.0;
  static const _step = Duration(milliseconds: 110);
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
  bool _toBed = false;
  bool _inBed = false;
  bool _still = false;
  bool _started = false;
  String _frame = 'idle0';
  _Act? _last;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    if (_started) return;
    _started = true;
    for (final f in ArtAssets.fedFrames) {
      if (f != 'place') precacheImage(AssetImage(BurrowMarmot.asset(widget.weight, f)), context);
    }
    if (_still) return;
    _rest(_rnd.nextInt(1200));
    _next();
  }

  @override
  void didUpdateWidget(BurrowMarmot old) {
    super.didUpdateWidget(old);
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
    _toBed = _inBed = false;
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
    final acts = [_Act.walk, _Act.walk, _Act.munch, _Act.look, _Act.roll, if (widget.canSleep) _Act.sleep]
      ..removeWhere((a) => a == _last);
    final act = acts[_rnd.nextInt(acts.length)];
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
        _goal = BurrowMarmot.bedX;
        _toBed = true;
    }
  }

  void _next() {
    if (!mounted) return;
    final goal = _goal;
    if (goal != null) {
      _walk(goal);
      return;
    }
    if (_queue.isEmpty) {
      if (_inBed) {
        // 다 자고 바닥으로 내려온다.
        setState(() {
          _inBed = false;
          _frame = 'r_crouch';
        });
        _timer = Timer(const Duration(milliseconds: 420), _next);
        _rest();
        return;
      }
      _last == null || _rnd.nextBool() ? _pick() : _rest();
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
      if (_toBed) {
        // 폴짝 올라가 옆으로 누웠다가 잠든다.
        _toBed = false;
        setState(() {
          _inBed = true;
          _frame = 'r_crouch';
        });
        _queue.addAll(const [('r_side0', 900), ('r_side1', 7000), ('r_side0', 700)]);
        _timer = Timer(const Duration(milliseconds: 420), _next);
      } else {
        _rest();
        _next();
      }
      return;
    }
    setState(() {
      _left = d < 0;
      _walkFrame++;
      _x += d.abs() < 7 ? d : 7 * d.sign;
    });
    widget.onMoved?.call(_x);
    _timer = Timer(_step, _next);
  }

  @override
  Widget build(BuildContext context) {
    const size = BurrowMarmot.frame;
    final kind = MarmotSize.fromWeight(widget.weight);
    final walking = _goal != null;
    final Widget body;
    if (walking) {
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
        flipX: _inBed,
        child: Image.asset(
          BurrowMarmot.asset(widget.weight, _frame),
          width: size,
          height: size,
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium,
        ),
      );
    }
    final asleep = _inBed && _frame == 'r_side1';
    return AnimatedPositioned(
      duration: walking ? _step : const Duration(milliseconds: 360),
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
            top: walking || _inBed ? 52 : 28,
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
