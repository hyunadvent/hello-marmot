import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../app/widgets/widgets.dart';
import '../art/marmot_acts.dart';
import '../services/audio_service.dart';
import '../services/burrow.dart';
import '../services/haptic_service.dart';
import 'burrow_marmot.dart';

const _img = 'assets/images/burrow';

/// 마멋이 금이 간 벽을 파내 새 방을 여는 장면. 다 파내면 저절로 닫히고, 화면을 누르면 건너뛴다.
class BurrowDigScreen extends StatefulWidget {
  const BurrowDigScreen({super.key, required this.room});
  final BurrowRoom room;

  @override
  State<BurrowDigScreen> createState() => _BurrowDigScreenState();
}

/// 장면 한 토막: 마멋 그림, 벽 단계(1~5), 보여 줄 ms, 흙이 튀는 쪽(-1 왼쪽, 1 오른쪽, 0 없음, 2 양쪽).
typedef _Beat = (String, int, int, int);

class _BurrowDigScreenState extends State<BurrowDigScreen> with SingleTickerProviderStateMixin {
  static const List<_Beat> _script = [
    ('l_tall', 1, 700, 0),
    ('d_up0', 1, 260, 0),
    ('d_down0', 1, 200, -1),
    ('d_up1', 1, 220, 0),
    ('d_down1', 2, 200, 1),
    ('d_up0', 2, 200, 0),
    ('d_down0', 2, 180, -1),
    ('d_up1', 2, 180, 0),
    ('d_down1', 3, 180, 1),
    ('d_wipe', 3, 800, 0),
    ('d_up0', 3, 180, 0),
    ('d_down0', 3, 160, -1),
    ('d_up1', 3, 160, 0),
    ('d_down1', 4, 160, 1),
    ('d_up0', 4, 160, 0),
    ('d_down0', 4, 160, -1),
    ('d_push', 4, 620, 0),
    ('d_push', 5, 420, 2),
    ('d_cheer', 5, 1900, 0),
  ];

  /// 흙덩이가 날아가는 시간을 잰다.
  late final _clock = AnimationController.unbounded(vsync: this);
  final _rnd = Random(7);
  final List<_Clod> _clods = [];
  Timer? _timer;
  int _i = -1;
  bool _started = false;
  bool _closed = false;

  /// 벽 그림. 다 뚫린 구멍으로는 새로 여는 방이 들여다보인다.
  String _hole(int stage) =>
      '$_img/${stage == 5 && widget.room == BurrowRoom.garden ? 'gdig' : 'dig'}_$stage.webp';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    for (final f in MarmotActs.digFrames) {
      precacheImage(AssetImage(BurrowMarmot.asset(2, f)), context);
    }
    for (var k = 1; k <= 5; k++) {
      precacheImage(AssetImage(_hole(k)), context);
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      _i = _script.length - 1;
      _timer = Timer(const Duration(milliseconds: 1600), _close);
      return;
    }
    _clock.animateTo(60, duration: const Duration(seconds: 60));
    _step();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _clock.dispose();
    super.dispose();
  }

  void _close() {
    if (_closed || !mounted) return;
    _closed = true;
    Navigator.of(context).pop();
  }

  void _step() {
    if (!mounted) return;
    if (_i + 1 >= _script.length) {
      _close();
      return;
    }
    final (_, stage, ms, side) = _script[_i + 1];
    final opened = _i >= 0 && stage == 5 && _script[_i].$2 < 5;
    setState(() => _i++);
    if (side != 0) {
      AudioService.instance.playSfx(opened ? Sfx.win : Sfx.reveal);
      HapticService.instance.light();
      for (final s in side == 2 ? const [-1, 1] : [side]) {
        for (var n = 0; n < (side == 2 ? 14 : 7); n++) {
          _clods.add(_Clod(_clock.value, s, _rnd));
        }
      }
    }
    _timer = Timer(Duration(milliseconds: ms), _step);
  }

  @override
  Widget build(BuildContext context) {
    final (frame, stage, _, side) = _script[_i < 0 ? 0 : _i];
    final open = stage == 5;
    return Scaffold(
      backgroundColor: const Color(0xFFA67850),
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _close,
        child: Stack(
          children: [
            Positioned.fill(child: Image.asset('$_img/dirt.webp', fit: BoxFit.cover, alignment: Alignment.topCenter)),
            SafeArea(
              child: Column(
                children: [
                  const SizedBox(height: 14),
                  WoodRibbon(title: open ? '${widget.room.label} 발견!' : '영차영차!', fontSize: 23, minWidth: 200),
                  Expanded(
                    child: Center(
                      child: FittedBox(
                        child: SizedBox(
                          width: 390,
                          height: 480,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Positioned.fill(child: Image.asset('$_img/dig_bg.webp', fit: BoxFit.fill)),
                              Positioned(
                                left: 45,
                                top: 102,
                                width: 300,
                                height: 300,
                                child: TweenAnimationBuilder<double>(
                                  key: ValueKey(stage),
                                  tween: Tween(begin: 0.9, end: 1),
                                  duration: const Duration(milliseconds: 260),
                                  curve: Curves.easeOutBack,
                                  builder: (_, v, child) => Transform.scale(scale: v, child: child),
                                  child: Image.asset(_hole(stage), gaplessPlayback: true),
                                ),
                              ),
                              Positioned.fill(child: Image.asset('$_img/rim.webp', fit: BoxFit.fill)),
                              AnimatedPositioned(
                                duration: const Duration(milliseconds: 300),
                                curve: Curves.easeOutCubic,
                                // 다 뚫리면 옆으로 비켜서 새 방을 보여 준다.
                                left: frame == 'd_cheer' ? 4 : 85,
                                top: 226,
                                width: 220,
                                height: 220,
                                child: Image.asset(
                                  BurrowMarmot.asset(2, frame),
                                  gaplessPlayback: true,
                                  filterQuality: FilterQuality.medium,
                                ),
                              ),
                              Positioned.fill(
                                child: IgnorePointer(
                                  child: AnimatedBuilder(
                                    animation: _clock,
                                    builder: (_, __) => Stack(children: _clods.map((c) => c.build(_clock.value)).nonNulls.toList()),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 4, 16, 18),
                    child: Text('화면을 누르면 건너뛰어요', style: TextStyle(color: Color(0xFFFFF6E0), fontSize: 15)),
                  ),
                ],
              ),
            ),
            if (open) const Positioned.fill(child: IgnorePointer(child: Confetti())),
          ],
        ),
      ),
    );
  }
}

/// 튀어 오르는 흙덩이 하나.
class _Clod {
  _Clod(this.born, int side, Random r)
    : x = 195 + side * (50 + r.nextDouble() * 40),
      y = 240 + r.nextDouble() * 60,
      vx = side * (40 + r.nextDouble() * 150),
      vy = -(140 + r.nextDouble() * 190),
      size = 10 + r.nextDouble() * 14,
      kind = r.nextInt(3),
      spin = (r.nextDouble() - 0.5) * 12;

  final double born, x, y, vx, vy, size, spin;
  final int kind;

  static const _life = 0.95;

  Widget? build(double now) {
    final t = now - born;
    if (t < 0 || t > _life) return null;
    return Positioned(
      left: x + vx * t - size / 2,
      top: y + vy * t + 420 * t * t - size / 2,
      width: size,
      height: size,
      child: Opacity(
        opacity: ((_life - t) / 0.25).clamp(0.0, 1.0),
        child: Transform.rotate(angle: spin * t, child: Image.asset('$_img/clod_$kind.webp')),
      ),
    );
  }
}
