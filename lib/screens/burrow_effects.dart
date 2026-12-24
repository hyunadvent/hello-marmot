import 'dart:math';

import 'package:flutter/material.dart';

import '../services/burrow.dart';

const _img = 'assets/images/burrow';

/// 효과가 한 바퀴 도는 시간(초). 모든 움직임이 이 안에서 딱 맞게 이어져 튀지 않는다.
const _sec = 24;

/// 움직이는 가구에 겹치는 효과. 가구 그림과 같은 크기의 자리에서 그 좌표로 그린다.
///
/// 방 전체를 날아다니는 반딧불 유리등만 `burrow_fireflies.dart`에 따로 있다.
class ItemEffect extends StatelessWidget {
  const ItemEffect._(this._paint);
  final List<Widget> Function(double t) _paint;

  /// [i]에 겹칠 효과. 없으면 null.
  static Widget? of(BurrowItem i) => switch (i.id) {
    'window_4' => const ItemEffect._(_meteors),
    'shelf_4' => const ItemEffect._(_aquarium),
    'table_4' => const ItemEffect._(_hearth),
    'stove_4' => const ItemEffect._(_heartSteam),
    _ => null,
  };

  /// [i]의 효과가 쓰는 그림. 처음 돌 때 깜빡이지 않게 미리 읽는다.
  static List<String> frames(BurrowItem i) => [
    for (final n in switch (i.id) {
      'lamp_4' => [for (var k = 0; k < 3; k++) 'fly_$k', 'fly_glow'],
      'window_4' => [
        for (var k = 0; k < 4; k++) ...['meteor_$k', 'twinkle_$k'],
        'stardust',
      ],
      'shelf_4' => [
        for (final s in ['a', 'b', 'c'])
          for (final k in ['0', '1', '2', '3', 'turn']) 'fish_${s}_$k',
        for (var k = 0; k < 8; k++) 'weed_$k',
        'bubble_0',
        'bubble_1',
        'bubble_pop',
      ],
      'table_4' => [for (var k = 0; k < 12; k++) 'fire_$k', 'ember_0', 'ember_1', 'fire_glow'],
      'stove_4' => [for (var k = 0; k < 30; k++) 'hsteam_$k', 'fire_glow'],
      _ => const <String>[],
    })
      '$_img/$n.webp',
  ];

  @override
  Widget build(BuildContext context) => EffectLoop(builder: (t) => Stack(clipBehavior: Clip.none, children: _paint(t)));
}

double _wave(double t, int times, [double at = 0]) => sin((t * times + at) * 2 * pi);

/// 한 바퀴에 [cycles]번 되풀이하는 [n]장짜리 움직임에서 지금 보일 장.
int _frame(double t, int cycles, int n, [double at = 0]) => (((t * cycles + at) % 1) * n).floor() % n;

Widget _sprite(String name, Offset at, double w, double h, {double opacity = 1, bool flip = false, double angle = 0}) {
  Widget child = Image.asset(
    '$_img/$name.webp',
    fit: BoxFit.fill,
    gaplessPlayback: true,
    filterQuality: FilterQuality.medium,
    opacity: opacity >= 1 ? null : AlwaysStoppedAnimation(max(0, opacity)),
  );
  if (angle != 0) child = Transform.rotate(angle: angle, child: child);
  if (flip) child = Transform.flip(flipX: true, child: child);
  return Positioned(left: at.dx - w / 2, top: at.dy - h / 2, width: w, height: h, child: child);
}

// ---- 별똥별 창문 (104×104) ----

/// 떨어지는 때(0~1), 나타나는 곳, 크기. 큰 별똥별이 지나면 창틀에서 별 가루가 흘러나온다.
const _falls = [
  (0.03, Offset(92, 14), 42.0),
  (0.13, Offset(70, 8), 34.0),
  (0.20, Offset(98, 24), 60.0),
  (0.385, Offset(84, 12), 44.0),
  (0.47, Offset(64, 8), 32.0),
  (0.50, Offset(96, 18), 40.0),
  (0.64, Offset(90, 10), 60.0),
  (0.80, Offset(98, 28), 34.0),
  (0.86, Offset(78, 8), 44.0),
];
const _fallTime = 1.3 / _sec, _dustTime = 2.6 / _sec;

/// 깜빡이는 별: 자리, 크기, 때.
const _stars = [
  (Offset(30, 34), 13.0, 0.0),
  (Offset(47, 20), 10.0, 0.35),
  (Offset(64, 40), 12.0, 0.6),
  (Offset(80, 34), 11.0, 0.15),
  (Offset(26, 54), 10.0, 0.8),
  (Offset(46, 50), 9.0, 0.5),
];

List<Widget> _meteors(double t) {
  final sky = <Widget>[];
  for (final (at, size, start) in _stars) {
    // 여섯 박자 가운데 네 박자만 반짝인다.
    final k = _frame(t, 10, 8, start);
    if (k < 6) sky.add(_sprite('twinkle_${const [0, 1, 2, 2, 3, 1][k]}', at, size, size));
  }
  final dust = <Widget>[];
  for (final (start, from, size) in _falls) {
    final u = ((t - start) % 1) / _fallTime;
    if (u < 1) {
      final way = 52 + size * 0.35;
      final head = from + Offset(-way * u, way * u);
      final fade = min(1.0, min(u / 0.18, (1 - u) / 0.3));
      sky.add(_sprite('meteor_${_frame(t, 288, 4)}', head + Offset(size / 4, -size / 4), size, size, opacity: fade));
    }
    if (size < 50) continue;
    final v = ((t - start - _fallTime * 0.7) % 1) / _dustTime;
    if (v >= 1) continue;
    for (var i = 0; i < 7; i++) {
      final w = (v * 1.35 - i * 0.05).clamp(0.0, 1.0);
      if (w <= 0 || w >= 1) continue;
      final side = (i - 3) / 3;
      dust.add(
        _sprite(
          'stardust',
          Offset(52 + side * (20 + 26 * w) + 3 * sin(w * 9 + i), 88 - 34 * w + (92 + 16 * (i % 3)) * w * w),
          11 - (i % 3) * 2.0,
          11 - (i % 3) * 2.0,
          opacity: min(1, (1 - w) * 2.4),
          angle: w * (i.isEven ? 4 : -4),
        ),
      );
    }
  }
  return [
    Positioned(
      left: 13,
      top: 11,
      width: 78,
      height: 78,
      child: ClipOval(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: -13,
              top: -11,
              width: 104,
              height: 104,
              child: Stack(clipBehavior: Clip.none, children: sky),
            ),
          ],
        ),
      ),
    ),
    ...dust,
  ];
}

// ---- 물방울 어항 (112×92) ----

/// 물고기(오른쪽 아래 도토리 집은 비켜 다닌다): 그림, 너비, 오가는 가운데·폭, 높이, 한 바퀴에 오가는 횟수, 때.
const _school = [
  ('b', 19.0, 40.0, 18.0, 45.0, 3, 0.55),
  ('c', 15.0, 40.0, 19.0, 58.0, 4, 0.2),
  ('a', 23.0, 56.0, 32.0, 31.0, 2, 0.0),
];

/// 물방울: 나오는 곳, 크기, 때, 한 바퀴에 나오는 횟수.
const _bubbles = [
  (Offset(80, 38), 6.0, 0.0, 6),
  (Offset(80, 38), 4.4, 0.16, 6),
  (Offset(80, 38), 5.2, 0.3, 6),
  (Offset(45, 68), 6.4, 0.5, 5),
  (Offset(45, 68), 4.6, 0.6, 5),
  (Offset(24, 66), 4.4, 0.1, 4),
];

List<Widget> _aquarium(double t) => [
  _sprite('weed_${_frame(t, 14, 8)}', const Offset(20, 57), 21, 35),
  _sprite('weed_${_frame(t, 14, 8, 0.4)}', const Offset(57, 61), 16, 27),
  _sprite('weed_${_frame(t, 14, 8, 0.7)}', const Offset(97, 60), 15, 26),
  for (final (kind, w, x, reach, y, times, at) in _school)
    () {
      final a = (t * times + at) * 2 * pi;
      final v = cos(a);
      // 가장자리에서 돌아설 때는 앞모습.
      final k = v.abs() < 0.17 ? 'turn' : '${_frame(t, 48 + times * 12, 4, at)}';
      return _sprite(
        'fish_${kind}_$k',
        Offset(x + reach * sin(a), y + 3 * _wave(t, times * 2 + 1, at)),
        w,
        w * 20 / 28,
        flip: v < 0,
      );
    }(),
  for (final (from, size, at, times) in _bubbles)
    () {
      final u = (t * times + at) % 1;
      const top = 21.0;
      final y = from.dy + (top - from.dy) * min(1, u / 0.86);
      final grow = size * (0.55 + 0.45 * min(1, u * 2));
      if (u > 0.93) return const SizedBox.shrink();
      return _sprite(
        u > 0.86 ? 'bubble_pop' : 'bubble_${_frame(t, 60, 2, at)}',
        Offset(from.dx + 2.2 * sin(u * 14 + at * 9), y),
        grow,
        grow,
      );
    }(),
];

// ---- 모닥불 벽난로 (120×136) ----

/// 불티: 나오는 곳, 옆으로 흐르는 폭, 높이, 크기, 때, 한 바퀴에 나오는 횟수.
const _embers = [
  (50.0, -16.0, 92.0, 7.0, 0.0, 7),
  (66.0, 14.0, 104.0, 6.0, 0.22, 8),
  (58.0, 6.0, 118.0, 7.5, 0.45, 6),
  (72.0, 22.0, 80.0, 5.5, 0.6, 7),
  (44.0, -24.0, 84.0, 5.5, 0.75, 8),
  (62.0, -8.0, 124.0, 6.0, 0.9, 5),
];

List<Widget> _hearth(double t) {
  final flick = 0.5 + 0.24 * _wave(t, 31) + 0.16 * _wave(t, 53, 0.3) + 0.1 * _wave(t, 79, 0.6);
  return [
    glowAt('fire_glow', const Offset(60, 104), 250 + 18 * flick, 0.42 + 0.2 * flick),
    glowAt('fire_glow', const Offset(52, 136), 250, 0.4 + 0.24 * flick, 0.34),
    _sprite('fire_${_frame(t, 20, 12)}', const Offset(60, 96.6), 63, 58),
    for (final (x, drift, rise, size, at, times) in _embers)
      () {
        final u = (t * times + at) % 1;
        return _sprite(
          'ember_${_frame(t, 96, 2, at)}',
          Offset(x + drift * u + 4 * sin(u * 11 + at * 7), 98 - rise * (1 - (1 - u) * (1 - u))),
          size,
          size,
          opacity: min(1, min(u * 8, (1 - u) * 1.8)),
        );
      }(),
  ];
}

// ---- 하트 무지개 오븐 (116×206) ----

List<Widget> _heartSteam(double t) {
  final u = (t * 6) % 1; // 4초마다 하트 하나
  final k = (u / 0.84 * 30).floor();
  final warm = 0.5 + 0.5 * _wave(t, 12);
  return [
    glowAt('fire_glow', const Offset(58, 178), 62 + 6 * warm, 0.5 + 0.4 * warm, 0.8),
    if (k < 30) _sprite('hsteam_$k', const Offset(42, 58), 84, 124),
  ];
}

// ---- 함께 쓰는 것 ----

/// [at]을 가운데로 둥글게(또는 [flat]만큼 납작하게) 번지는 빛.
Widget glowAt(String name, Offset at, double size, double opacity, [double flat = 1]) => Positioned(
  left: at.dx - size / 2,
  top: at.dy - size * flat / 2,
  width: size,
  height: size * flat,
  child: Image.asset(
    '$_img/$name.webp',
    fit: BoxFit.fill,
    gaplessPlayback: true,
    opacity: AlwaysStoppedAnimation(opacity.clamp(0.0, 1.0)),
  ),
);

/// 0~1을 [_sec]초 동안 되풀이한다. 애니메이션을 끈 기기에서는 한 장면으로 멈춰 있다.
class EffectLoop extends StatefulWidget {
  const EffectLoop({super.key, required this.builder});
  final Widget Function(double t) builder;

  @override
  State<EffectLoop> createState() => _EffectLoopState();
}

class _EffectLoopState extends State<EffectLoop> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(seconds: _sec), value: 0.4);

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
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(child: AnimatedBuilder(animation: _c, builder: (_, __) => widget.builder(_c.value))),
  );
}
