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
  starry('별빛 언덕', 31, 1240, Color(0xFF6474A6)),
  lake('새벽 호수', 41, 1190, Color(0xFF9CD2D4)),
  maple('단풍 골짜기', 51, 1190, Color(0xFFE6AC78)),
  snow('눈꽃 마을', 61, 1190, Color(0xFFDDE8F6)),
  cherry('벚꽃 동산', 71, 1190, Color(0xFFF5D0D8)),
  cloud('구름 나라', 81, 1080, Color(0xFFB4D8F4)),
  rainbow('무지개 정원', 90, 1410, Color(0xFFD6EFC4));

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

  static MapZone of(int stage) => values.lastWhere((z) => z.first <= stage, orElse: () => values.first);

  static const _dir = 'assets/images/map';
  static const sky = '$_dir/sky.webp';
  static String prop(String name) => '$_dir/prop_$name.webp';

  /// 이 구역을 그리는 데 쓰는 그림.
  List<String> get images => [
    ground,
    pebble,
    for (final s in const ['open', 'cleared', 'locked']) stone(s),
    for (final p in {
      for (final (at, _, p, _, _) in _props)
        if (of(at.round()) == this) p,
    })
      prop(p),
    if (this == values.last) sky,
  ];

  /// 이 구역과 위아래 구역의 그림. 구역이 많아 한꺼번에 읽으면 메모리를 너무 쓰므로 가까운 것만 미리 읽는다.
  Set<String> get imagesNearby => {
    for (final z in values)
      if ((z.index - index).abs() <= 1) ...z.images,
  };
}

/// 소품: (스테이지 높이, 오른쪽인지, 그림, 높이, 가장자리에서 거리). 거리가 음수면 화면 밖으로 조금 잘린다.
/// 자리는 돌이 치우친 반대쪽(넓은 쪽)에 맞춰 골랐다. 위(먼 곳)부터 그려야 앞의 것이 덮는다.
const List<(double, bool, String, double, double)> _props = [
  // 무지개 정원
  (100.71, false, 'rainbow', 61, 4),
  (99.92, false, 'gemflower', 51, 37),
  (99.12, false, 'lollitree', 104, -6),
  (98.36, false, 'gemflower', 47, -2),
  (97.55, true, 'rainbow', 62, -9),
  (96.90, true, 'gemflower', 48, 24),
  (96.18, true, 'lollitree', 106, -7),
  (95.41, false, 'gemflower', 45, 8),
  (94.64, false, 'rainbow', 63, 5),
  (93.82, false, 'gemflower', 52, 39),
  (92.96, false, 'lollitree', 101, -17),
  (92.27, true, 'gemflower', 47, 19),
  (91.65, true, 'rainbow', 64, -8),
  (90.88, true, 'gemflower', 51, 43),
  (90.23, true, 'lollitree', 106, -17),
  // 구름 나라
  (89.06, false, 'pinwheel', 66, 38),
  (88.23, false, 'cloud', 52, -4),
  (87.44, false, 'balloon', 100, 4),
  (86.75, true, 'cloud', 48, 8),
  (85.91, true, 'pinwheel', 71, 30),
  (85.23, true, 'cloud', 52, -1),
  (84.49, false, 'balloon', 103, 3),
  (83.74, false, 'cloud', 45, 17),
  (82.97, false, 'pinwheel', 72, 33),
  (82.12, false, 'cloud', 50, -8),
  (81.47, true, 'balloon', 98, 9),
  // 벚꽃 동산
  (79.84, true, 'cherry', 114, -27),
  (79.10, false, 'cherry', 107, -35),
  (78.47, false, 'picnic', 49, 8),
  (77.80, false, 'tulip', 50, 28),
  (77.04, false, 'cherry', 113, -21),
  (76.33, true, 'cherry', 98, -27),
  (75.70, true, 'picnic', 48, 14),
  (74.98, true, 'tulip', 48, 20),
  (74.15, true, 'cherry', 114, -29),
  (73.44, false, 'cherry', 99, -29),
  (72.62, false, 'picnic', 49, 9),
  (71.93, false, 'tulip', 48, 38),
  (71.11, false, 'cherry', 118, -27),
  // 눈꽃 마을
  (69.86, true, 'snowpine', 106, -15),
  (69.15, true, 'snowbush', 40, 24),
  (68.29, false, 'snowman', 73, 6),
  (67.54, false, 'snowpine', 112, -12),
  (66.69, false, 'snowpine', 102, -20),
  (65.90, false, 'snowbush', 42, 34),
  (65.21, true, 'snowman', 74, 21),
  (64.46, true, 'snowpine', 118, -11),
  (63.68, true, 'snowpine', 102, -16),
  (62.95, true, 'snowbush', 41, 0),
  (62.26, false, 'snowman', 72, 25),
  (61.47, false, 'snowpine', 110, -16),
  // 단풍 골짜기
  (60.11, false, 'maple', 111, -22),
  (59.33, true, 'maple', 103, -18),
  (58.68, true, 'acorns', 38, 41),
  (57.83, true, 'pumpkin', 46, 23),
  (57.18, false, 'maple', 114, -14),
  (56.50, false, 'maple', 109, -23),
  (55.83, false, 'acorns', 37, 25),
  (55.07, false, 'pumpkin', 50, 14),
  (54.30, true, 'maple', 112, -21),
  (53.67, true, 'maple', 110, -33),
  (52.94, true, 'acorns', 38, 28),
  (52.17, true, 'pumpkin', 48, 15),
  (51.47, false, 'maple', 118, -16),
  // 새벽 호수
  (49.89, false, 'cattail', 77, -2),
  (49.13, true, 'lotus', 42, -5),
  (48.31, true, 'rowboat', 47, 12),
  (47.65, true, 'lotus', 44, 40),
  (46.83, true, 'cattail', 76, 0),
  (46.09, false, 'lotus', 36, 5),
  (45.41, false, 'rowboat', 47, 15),
  (44.58, false, 'lotus', 41, 34),
  (43.88, false, 'cattail', 74, -1),
  (43.05, true, 'lotus', 42, 16),
  (42.23, true, 'rowboat', 48, 13),
  (41.54, true, 'lotus', 44, 17),
  (40.75, false, 'cattail', 79, 7),
  // 별빛 언덕(돌이 치우친 반대쪽을 번갈아 쓴다)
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

/// 지도 길의 땅과 소품(돌 뒤). [yOf]는 스테이지(소수 가능)의 세로 위치.
/// 지금 화면 둘레인 [from]~[to] 스테이지만 그린다.
class MapScenery extends StatelessWidget {
  const MapScenery({
    super.key,
    required this.width,
    required this.height,
    required this.yOf,
    required this.from,
    required this.to,
  });

  final double width;
  final double height;
  final double Function(double stage) yOf;
  final int from;
  final int to;

  /// 구역이 그릴 범위에 걸치는지(가장자리 풀잎까지 한 줄 넉넉히).
  bool _seen(MapZone z) => z.first - 1 <= to && (z == MapZone.values.last || MapZone.values[z.index + 1].first >= from);

  /// 땅 그림 위쪽에서 풀잎 가장자리까지의 높이(윗구역과 겹친다).
  static const _edge = 34.0;

  /// 마지막 구역의 땅이 시작하는 높이. 그 위는 하늘이다.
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
          if (_seen(MapZone.values.last))
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: 150,
              child: _img(MapZone.sky, fit: BoxFit.none, align: Alignment.topCenter),
            ),
          // 먼 구역(위)부터 그리고, 가까운 구역의 풀잎 가장자리가 그 위에 겹친다.
          for (final z in MapZone.values.reversed.where(_seen))
            Positioned(
              key: ValueKey(z),
              left: 0,
              right: 0,
              top: z == MapZone.values.last ? _skyLine - _edge : yOf(MapZone.values[z.index + 1].first - 0.5) - _edge,
              height: z.groundHeight,
              child: _img(z.ground, fit: BoxFit.none, align: Alignment.topCenter),
            ),
          for (final (at, right, name, h, dist) in _props.where((p) => p.$1 >= from && p.$1 <= to))
            Positioned(
              key: ValueKey(at),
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
  const MapPebbles({super.key, required this.points, required this.from, required this.to});

  /// 돌 1, 2, 3 … 의 중심.
  final List<Offset> points;

  /// 그릴 스테이지 범위.
  final int from;
  final int to;

  @override
  Widget build(BuildContext context) {
    final out = <Widget>[];
    for (var i = math.min(points.length - 2, to - 1); i >= math.max(0, from - 1); i--) {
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
