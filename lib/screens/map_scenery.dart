import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/widgets/widgets.dart';

/// 징검다리 지도의 구역. 표지판이 서는 돌부터 다음 구역 앞까지 땅·소품·돌이 모두 바뀐다.
/// 그림은 `tools/art/map_art.py`가 만든다.
enum MapZone {
  meadow('풀밭', 1, 500, Color(0xFFC9D68B)),
  sprout('새싹', 5, 380, Color(0xFFD6EB9A)),
  field('들판', 8, 380, Color(0xFFF0D184)),
  woods('숲 입구', 11, 1050, Color(0xFF8FB46B)),
  forest('큰 숲', 20, 220, Color(0xFF568068)),
  honey('꿀벌 언덕', 21, 1190, Color(0xFFEBC67E)),
  starry('별빛 언덕', 31, 1240, Color(0xFF6474A6));

  const MapZone(this.label, this.first, this.groundHeight, this.tint);

  /// 표지판 글.
  final String label;

  /// 표지판이 서는 첫 스테이지.
  final int first;

  /// 땅 그림의 높이(너비는 440).
  final double groundHeight;

  /// 화면 전체 바탕에 옅게 입히는 색.
  final Color tint;

  String get ground => '$_dir/ground_$name.webp';
  String get pebble => '$_dir/pebble_$name.webp';
  String stone(String state) => '$_dir/stone_${name}_$state.webp';

  static MapZone of(int stage) => values.lastWhere((z) => z.first <= stage);

  static const _dir = 'assets/images/map';
  static const sky = '$_dir/sky.webp';
  static String prop(String name) => '$_dir/prop_$name.webp';

  /// 지도를 열기 전에 읽어 둘 그림.
  static final List<String> images = [
    for (final z in values) ...[
      z.ground,
      z.pebble,
      for (final s in const ['open', 'cleared', 'locked']) z.stone(s),
    ],
    sky,
    for (final p in {for (final (_, _, p, _, _) in _props) p}) prop(p),
  ];
}

/// 소품: (스테이지 높이, 오른쪽인지, 그림, 높이, 가장자리에서 거리). 거리가 음수면 화면 밖으로 조금 잘린다.
/// 자리는 돌이 치우친 반대쪽(넓은 쪽)에 맞춰 골랐다. 위(먼 곳)부터 그려야 앞의 것이 덮는다.
const List<(double, bool, String, double, double)> _props = [
  // 별빛 언덕(돌이 치우친 반대쪽을 번갈아 쓴다)
  (40.75, true, 'nightpine', 104, -14),
  (40.35, false, 'nightpine', 116, -20),
  (39.55, false, 'crystal', 58, 8),
  (39.05, false, 'starflower', 44, 40),
  (38.35, true, 'starflower', 42, 10),
  (37.55, true, 'nightpine', 112, -22),
  (36.95, true, 'crystal', 54, 24),
  (36.25, true, 'lantern', 92, 8),
  (35.55, false, 'starflower', 42, 8),
  (34.65, false, 'nightpine', 114, -20),
  (34.05, false, 'starflower', 46, 44),
  (33.45, false, 'crystal', 52, 6),
  (32.55, true, 'starflower', 42, 14),
  (31.95, true, 'nightpine', 108, -24),
  (31.55, true, 'crystal', 48, 52),
  (30.75, false, 'lantern', 84, -10),
  // 꿀벌 언덕
  (30.05, true, 'sunflower', 76, -4),
  (29.45, false, 'lavender', 46, 12),
  (28.85, false, 'beehive', 80, 8),
  (28.20, false, 'sunflower', 78, -8),
  (27.35, true, 'lavender', 44, 6),
  (26.65, true, 'honeypot', 46, 22),
  (26.10, true, 'sunflower', 80, 4),
  (25.45, true, 'lavender', 46, -6),
  (24.55, false, 'sunflower', 74, -6),
  (23.90, false, 'beehive', 78, 12),
  (23.15, false, 'honeypot', 44, 16),
  (22.55, false, 'lavender', 46, 2),
  (21.75, true, 'sunflower', 78, 0),
  (20.72, false, 'lavender', 38, -8),
  // 큰 숲
  (20.36, true, 'bigtree', 176, -84),
  (20.02, true, 'glowshroom', 38, 62),
  (19.62, true, 'fern', 36, 10),
  (19.55, false, 'glowshroom', 34, 14),
  // 숲 입구(위로 갈수록 나무가 커지고 많아진다)
  (19.25, true, 'bigtree', 168, -70),
  (18.95, false, 'pine', 112, -26),
  (18.45, true, 'fern', 32, 18),
  (17.75, false, 'pine', 118, -14),
  (17.45, false, 'bush', 38, 34),
  (17.10, true, 'tree', 106, -44),
  (16.45, true, 'pine', 112, -18),
  (16.15, false, 'log', 38, 8),
  (15.55, true, 'fern', 32, 10),
  (15.25, false, 'tree', 112, -30),
  (14.55, true, 'bush', 40, -6),
  (14.35, false, 'pine', 100, -22),
  (13.55, true, 'tree', 108, -22),
  (13.05, true, 'log', 36, 8),
  (12.98, false, 'bush', 38, 4),
  (12.15, true, 'pine', 96, -20),
  (11.75, false, 'tree', 100, -20),
  (11.35, true, 'fern', 30, 14),
  (10.72, true, 'bush', 38, -8),
  // 들판
  (10.30, false, 'wheat', 60, 4),
  (9.95, true, 'hay', 52, 6),
  (9.45, false, 'poppy', 40, 16),
  (9.10, true, 'wheat', 54, 6),
  (8.72, false, 'hay', 46, 10),
  (8.45, false, 'wheat', 58, -10),
  (7.70, true, 'poppy', 38, 14),
  // 새싹
  (7.28, true, 'can', 40, 14),
  (6.55, false, 'seedbed', 36, 6),
  (6.10, true, 'seedbed', 36, 8),
  (5.62, false, 'can', 36, 16),
  (4.72, true, 'seedbed', 34, 10),
  // 풀밭
  (4.35, false, 'fence', 40, -12),
  (3.45, true, 'burrow', 44, 8),
  (2.55, false, 'burrow', 40, 10),
  (1.62, true, 'fence', 40, -14),
  (0.72, false, 'bush', 38, 6),
];

/// 지도 길 전체의 땅과 소품(돌 뒤). [yOf]는 스테이지(소수 가능)의 세로 위치.
class MapScenery extends StatelessWidget {
  const MapScenery({super.key, required this.width, required this.height, required this.yOf});

  final double width;
  final double height;
  final double Function(double stage) yOf;

  /// 땅 그림 위쪽에서 풀잎 가장자리까지의 높이(윗구역과 겹친다).
  static const _edge = 34.0;

  /// 마지막 구역의 땅이 시작하는 높이. 그 위는 밤하늘이다.
  static const _skyLine = 84.0;

  static Widget _img(String path, {double? height, BoxFit? fit, Alignment align = Alignment.center}) => Image.asset(
    path,
    height: height,
    fit: fit,
    alignment: align,
    gaplessPlayback: true,
    excludeFromSemantics: true,
    filterQuality: FilterQuality.medium,
  );

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 150,
            child: _img(MapZone.sky, fit: BoxFit.none, align: Alignment.topCenter),
          ),
          // 먼 구역(위)부터 그리고, 가까운 구역의 풀잎 가장자리가 그 위에 겹친다.
          for (final z in MapZone.values.reversed)
            Positioned(
              left: 0,
              right: 0,
              top: z == MapZone.values.last ? _skyLine - _edge : yOf(MapZone.values[z.index + 1].first - 0.5) - _edge,
              height: z.groundHeight,
              child: _img(z.ground, fit: BoxFit.none, align: Alignment.topCenter),
            ),
          for (final (at, right, name, h, dist) in _props)
            Positioned(
              left: right ? null : dist,
              right: right ? dist : null,
              top: yOf(at) - h,
              child: _img(MapZone.prop(name), height: h, fit: BoxFit.fitHeight),
            ),
        ],
      ),
    );
  }
}

/// 돌 사이를 잇는 작은 디딤돌. 구역마다 재료가 다르다.
class MapPebbles extends StatelessWidget {
  const MapPebbles({super.key, required this.points});

  /// 돌 1, 2, 3 … 의 중심.
  final List<Offset> points;

  @override
  Widget build(BuildContext context) {
    final out = <Widget>[];
    for (var i = points.length - 2; i >= 0; i--) {
      final a = points[i], b = points[i + 1];
      for (final (t, w, sway) in const [(0.67, 21.0, 6.0), (0.48, 25.0, -6.0)]) {
        final p = Offset.lerp(a, b, t)!;
        // 구역 경계(0.5)를 넘으면 윗구역 재료.
        final z = MapZone.of(t > 0.5 ? i + 2 : i + 1);
        final h = w * 17 / 24;
        out.add(
          Positioned(
            left: p.dx - w / 2 + (i.isEven ? sway : -sway),
            top: p.dy - h / 2 + 6,
            width: w,
            height: h,
            child: MapScenery._img(z.pebble, fit: BoxFit.fill),
          ),
        );
      }
    }
    return Stack(children: out);
  }
}

/// 별빛 언덕에 떠다니는 반딧불. 움직임 줄이기 설정이면 멈춰 있다.
class Fireflies extends StatefulWidget {
  const Fireflies({super.key});

  @override
  State<Fireflies> createState() => _FirefliesState();
}

class _FirefliesState extends State<Fireflies> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(seconds: 12));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      RepaintBoundary(child: CustomPaint(painter: _FireflyPainter(_c), size: Size.infinite));
}

class _FireflyPainter extends CustomPainter {
  _FireflyPainter(this.t) : super(repaint: t);
  final Animation<double> t;

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(5);
    final v = t.value * 2 * math.pi;
    for (var i = 0; i < size.height ~/ 44; i++) {
      final x = rnd.nextDouble() * size.width, y = rnd.nextDouble() * size.height;
      final p = rnd.nextDouble() * 6.28, k = 1 + rnd.nextInt(2);
      final c = Offset(x + 14 * math.sin(v * k + p), y + 9 * math.cos(v * (3 - k) + p));
      final glow = 0.35 + 0.65 * (0.5 + 0.5 * math.sin(v * (k + 2) + p * 3));
      canvas.drawCircle(
        c,
        6,
        Paint()
          ..color = const Color(0xFFF4F7A0).withValues(alpha: 0.34 * glow)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
      canvas.drawCircle(c, 1.7, Paint()..color = const Color(0xFFFFFFD8).withValues(alpha: glow));
    }
  }

  @override
  bool shouldRepaint(_FireflyPainter old) => false;
}

/// 화면 전체 바탕: 잔디밭 위에 지금 보이는 구역의 색을 부드럽게 입힌다.
class ZoneBackdrop extends StatelessWidget {
  const ZoneBackdrop({super.key, required this.zone, required this.child});

  final ValueNotifier<MapZone> zone;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return MeadowBackdrop(
      child: Stack(
        fit: StackFit.expand,
        children: [
          ValueListenableBuilder(
            valueListenable: zone,
            builder:
                (_, z, __) => AnimatedContainer(
                  duration: const Duration(milliseconds: 600),
                  color: z.tint.withValues(alpha: z == MapZone.meadow ? 0 : 0.72),
                ),
          ),
          child,
        ],
      ),
    );
  }
}
