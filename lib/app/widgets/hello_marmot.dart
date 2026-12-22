import 'dart:async';

import 'package:flutter/material.dart';

import '../../services/boot_splash.dart';

/// 프레임 하나: (그림 이름, 보여 줄 ms).
typedef _Beat = (String, int);

/// 손을 흔들며 인사하는 마멋(타이틀·로비). 자세마다 따로 그린 그림을 차례로 바꿔 끼운다.
/// 손 흔들기(팔·손목·고개·꼬리가 함께 움직임) → 숨쉬기 → 깜빡임 → 고개 갸웃 → 다시 인사.
/// 그림은 `tools/art/hello_frames.py`가 만든다. 자리는 `MarmotSprite(pose: wave, height:)`와 똑같다.
class HelloMarmot extends StatefulWidget {
  const HelloMarmot({super.key, this.height = 220});

  final double height;

  static String frame(String name) => 'assets/images/hello/$name.webp';

  /// 보이는 크기만큼만 풀어 메모리를 아끼는 그림.
  static ImageProvider image(BuildContext context, String name, double height) => ResizeImage(
    AssetImage(frame(name)),
    height: (height * MediaQuery.devicePixelRatioOf(context)).ceil(),
    policy: ResizeImagePolicy.fit,
  );

  /// 타이틀 첫 프레임(첫 화면의 마멋과 같은 자세). 로딩 때 미리 읽는다.
  static ImageProvider titleFirst(BuildContext context) => image(context, 'w00', 220);

  @override
  State<HelloMarmot> createState() => _HelloMarmotState();
}

class _HelloMarmotState extends State<HelloMarmot> {
  static const _wave = 10; // 한 번 흔드는 프레임 수

  static List<_Beat> _swing(String kind, int ms) => [
    for (var i = 0; i < _wave; i++) ('$kind${i.toString().padLeft(2, '0')}', ms),
  ];
  static const List<_Beat> _breath = [('r0', 260), ('r1', 170), ('r2', 170), ('r3', 320), ('r2', 170), ('r1', 170)];
  static const List<_Beat> _blink = [('b0', 50), ('b1', 100), ('b0', 50)];

  /// 한 바퀴(약 8초).
  static final List<_Beat> _loop = [
    ..._swing('w', 66),
    ..._swing('h', 62),
    ..._swing('w', 66),
    ('w00', 120),
    ('d0', 80),
    ..._breath,
    ..._blink,
    ..._breath,
    ('t0', 90),
    ('t1', 520),
    ..._blinkTilted,
    ('t0', 90),
    ..._breath,
    ..._blink,
    ('r0', 160),
    ('d0', 80),
  ];
  static const List<_Beat> _blinkTilted = [('t0', 120), ('t1', 480)];

  static final Set<String> _names = {for (final (n, _) in _loop) n};

  Timer? _timer;
  int _i = 0;
  bool _started = false;
  Map<String, ImageProvider> _images = const {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _images = {for (final n in _names) n: HelloMarmot.image(context, n, widget.height)};
    if (!MediaQuery.disableAnimationsOf(context)) _load();
  }

  /// 프레임을 모두 읽은 뒤에 움직이기 시작한다(중간에 끊기거나 깜빡이지 않게).
  Future<void> _load() async {
    var ok = true;
    await Future.wait([for (final p in _images.values) precacheImage(p, context, onError: (_, __) => ok = false)]);
    await BootSplash.cleared; // 첫 화면의 같은 그림과 겹쳐 있는 동안은 가만히 있는다.
    if (mounted && ok) _timer = Timer(const Duration(milliseconds: 350), _next);
  }

  void _next() {
    if (!mounted) return;
    final before = _loop[_i].$1;
    _i = (_i + 1) % _loop.length;
    final (name, ms) = _loop[_i];
    if (name != before) setState(() {});
    _timer = Timer(Duration(milliseconds: ms), _next);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  // 그림은 원래 캔버스(1206×1000)에서 마멋이 있는 가로 140~1040만 담고 있다.
  static const _w = 1206 / 1000;

  @override
  Widget build(BuildContext context) {
    final h = widget.height;
    return SizedBox(
      width: h * _w,
      height: h,
      child: Stack(
        children: [
          Positioned(
            left: h * 0.140,
            top: 0,
            width: h * 0.900,
            height: h,
            child: Image(
              image: _images[_loop[_i].$1]!,
              fit: BoxFit.fill,
              gaplessPlayback: true,
              filterQuality: FilterQuality.medium,
              excludeFromSemantics: true,
            ),
          ),
        ],
      ),
    );
  }
}
