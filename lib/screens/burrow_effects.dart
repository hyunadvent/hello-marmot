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
    'frame_4' => const ItemEffect._(_butterflies),
    'plant_4' => const ItemEffect._(_blossoms),
    'counter_4' => const ItemEffect._(_chocolate),
    'bed_4' => const ItemEffect._(_royalBed),
    'gsky_4' => const ItemEffect._(_balloon),
    'pond_4' => const ItemEffect._(_frogPond),
    'swing_4' => const ItemEffect._(_flowerSwing),
    'gbed_4' => const ItemEffect._(_tulips),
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
      'frame_4' => [
        for (final s in ['a', 'b', 'c'])
          for (var k = 0; k < 8; k++) 'butter_${s}_$k',
        'jewel_dust',
        ..._glints,
      ],
      'plant_4' => [
        for (var k = 0; k < 24; k++) 'canopy_$k',
        for (var k = 0; k < 8; k++) 'petal_$k',
        'rose_glow',
        ..._glints,
      ],
      'counter_4' => [for (var k = 0; k < 12; k++) 'choco_$k', ..._glints],
      'bed_4' => [
        for (var k = 0; k < 24; k++) 'drape_$k',
        for (var k = 0; k < 4; k++) 'meteor_$k',
        'stardust',
        'royal_glow',
        ..._glints,
      ],
      'gsky_4' => [for (var k = 0; k < 12; k++) 'balloon_$k', ..._glints],
      'pond_4' => [
        for (var k = 0; k < 7; k++) ...['frog_a_$k', 'frog_b_$k'],
        for (var k = 0; k < 10; k++) 'frog_c_$k',
        for (var k = 0; k < 8; k++) 'ripple_$k',
        for (var k = 0; k < 3; k++) 'note_$k',
      ],
      'swing_4' => [for (var k = 0; k < 24; k++) 'gswing_$k', for (var k = 0; k < 8; k++) 'petal_$k'],
      'gbed_4' => [
        for (var k = 0; k < 16; k++) 'tulip_$k',
        for (var k = 0; k < 8; k++) ...['bfly_a_$k', 'bfly_b_$k'],
      ],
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

// ---- 도장 전용 가구 ----

const _glints = ['twinkle_0', 'twinkle_1', 'twinkle_2', 'twinkle_3'];

/// 금과 보석이 번갈아 반짝인다: 자리, 크기, 때. 한 바퀴에 [cycles]번씩.
List<Widget> _glint(double t, List<(Offset, double, double)> spots, [int cycles = 9]) => [
  for (final (at, size, start) in spots)
    if (_frame(t, cycles, 16, start) case final k when k < 6)
      _sprite('twinkle_${const [0, 1, 2, 2, 3, 1][k]}', at, size, size),
];

// ---- 보석 나비 액자 (80×92) ----

/// 나비: 그림, 너비, 노니는 곳, 폭, 높이, 도는 횟수(가로·세로), 때.
const _butters = [
  ('c', 25.0, Offset(44, 40), 34.0, 24.0, 3, 5, 0.3),
  ('b', 28.0, Offset(34, 62), 44.0, 26.0, 4, 3, 0.62),
  ('a', 34.0, Offset(42, 44), 56.0, 40.0, 2, 3, 0.0),
];

List<Widget> _butterflies(double t) {
  final dust = <Widget>[], flies = <Widget>[];
  for (final (kind, size, home, w, h, fx, fy, start) in _butters) {
    Offset at(double t) {
      final a = (t + start) * 2 * pi;
      return home + Offset(w * sin(a * fx), h * sin(a * fy + 0.8) + 2.4 * sin(a * 41));
    }

    final p = at(t), v = at(t + 0.002) - p;
    // 지나온 길에 보석 가루가 반짝이며 내려앉는다.
    const n = 7;
    for (var i = 0; i < n; i++) {
      final step = 1 / 160;
      final u = ((t * 160) % 1 + i) / n; // 0 방금 ~ 1 사라짐
      final from = at(t - u * n * step);
      final s = size * 0.36 * (1 - 0.6 * u);
      dust.add(_sprite('jewel_dust', from + Offset(0, 5 + 16 * u * u), s, s, opacity: 0.95 * (1 - u)));
    }
    flies.add(_sprite('butter_${kind}_${_frame(t, 54, 8, start)}', p, size, size * 0.9, flip: v.dx < 0));
  }
  return [
    ..._glint(t, const [
      (Offset(40, 6), 13, 0.0),
      (Offset(8, 42), 10, 0.3),
      (Offset(72, 62), 10, 0.55),
      (Offset(14, 22), 10, 0.8),
    ]),
    ...dust,
    ...flies,
  ];
}

// ---- 황금 벚꽃 나무 (94×106) ----

/// 꽃잎: 떨어지는 곳, 옆으로 흐르는 폭, 크기, 때, 한 바퀴에 떨어지는 횟수.
const _petals = [
  (Offset(18, 48), -20.0, 8.5, 0.0, 5),
  (Offset(34, 40), -24.0, 7.5, 0.35, 4),
  (Offset(50, 46), 16.0, 7.0, 0.7, 5),
  (Offset(66, 44), 26.0, 8.5, 0.15, 4),
  (Offset(78, 50), 18.0, 7.5, 0.5, 5),
  (Offset(28, 30), -36.0, 6.5, 0.82, 4),
  (Offset(70, 28), 38.0, 7.0, 0.62, 4),
];

List<Widget> _blossoms(double t) {
  final v = 0.5 + 0.5 * _wave(t, 6);
  return [
    glowAt('rose_glow', const Offset(47, 40), 160 + 14 * v, 0.5 + 0.25 * v),
    _sprite('canopy_${_frame(t, 7, 24)}', const Offset(47, 53), 94, 106),
    for (final (from, drift, size, at, times) in _petals)
      () {
        final u = (t * times + at) % 1;
        return _sprite(
          'petal_${_frame(t, times * 5, 8, at)}',
          from + Offset(drift * u + 6 * sin(u * 4 * pi + at * 9), (103 - from.dy) * u),
          size,
          size,
          opacity: min(1, min(u * 7, (1 - u) * 5)),
        );
      }(),
    ..._glint(t, const [
      (Offset(24, 79), 12, 0.0),
      (Offset(69, 79), 11, 0.4),
      (Offset(45, 66), 10, 0.7),
      (Offset(54, 88), 9, 0.2),
    ]),
  ];
}

// ---- 초콜릿 분수 (104×134) ----

List<Widget> _chocolate(double t) => [
  _sprite('choco_${_frame(t, 22, 12)}', const Offset(52, 40), 76, 84),
  ..._glint(t, const [
    (Offset(26, 64), 13, 0.0),
    (Offset(78, 66), 12, 0.35),
    (Offset(44, 102), 12, 0.6),
    (Offset(16, 120), 10, 0.85),
    (Offset(88, 97), 10, 0.2),
    (Offset(68, 41), 10, 0.5),
  ]),
];

// ---- 별빛 왕실 침대 (150×168) ----

/// 캐노피 안쪽 밤하늘에 떨어지는 별똥별: 때, 나타나는 곳, 크기.
const _bedFalls = [
  (0.05, Offset(112, 38), 28.0),
  (0.24, Offset(84, 34), 22.0),
  (0.39, Offset(120, 48), 34.0),
  (0.58, Offset(98, 36), 24.0),
  (0.74, Offset(118, 42), 32.0),
  (0.90, Offset(80, 36), 24.0),
];

List<Widget> _royalBed(double t) {
  final v = 0.5 + 0.5 * _wave(t, 5);
  const sky = Rect.fromLTRB(17, 40, 133, 90);
  return [
    glowAt('royal_glow', const Offset(75, 78), 250 + 16 * v, 0.34 + 0.18 * v),
    Positioned.fromRect(
      rect: sky,
      child: ClipRect(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: -sky.left,
              top: -sky.top,
              width: 150,
              height: 168,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  ..._glint(t, const [
                    (Offset(46, 64), 13, 0.0),
                    (Offset(62, 74), 10, 0.3),
                    (Offset(76, 60), 12, 0.55),
                    (Offset(84, 82), 9, 0.75),
                    (Offset(54, 84), 9, 0.15),
                    (Offset(112, 82), 10, 0.45),
                  ], 11),
                  for (final (start, from, size) in _bedFalls)
                    if (((t - start) % 1) / (1.5 / _sec) case final u when u < 1)
                      _sprite(
                        'meteor_${_frame(t, 288, 4)}',
                        from + Offset(-62 * u + size / 4, 62 * u - size / 4),
                        size,
                        size,
                        opacity: min(1, min(u / 0.18, (1 - u) / 0.3)),
                      ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
    _sprite('drape_${_frame(t, 7, 24)}', const Offset(75, 84), 150, 168),
    // 왕관에서 흘러나온 별 가루가 지붕을 타고 내려와 침대 앞으로 흩날린다.
    for (var i = 0; i < 10; i++)
      () {
        final u = (t * 4 + i * 0.1) % 1;
        final side = i.isEven ? -1.0 : 1.0, far = 0.35 + 0.65 * ((i * 7) % 10) / 9;
        final size = 9.0 - (i % 3) * 1.6;
        return _sprite(
          'stardust',
          Offset(75 + side * far * 78 * sqrt(u) + 4 * sin(u * 9 + i), 6 + 14 * u + 118 * u * u),
          size,
          size,
          opacity: min(1, min(u * 8, (1 - u) * 2.2)),
          angle: u * 5 * side,
        );
      }(),
    ..._glint(t, const [
      (Offset(75, 5), 17, 0.0),
      (Offset(10, 17), 12, 0.3),
      (Offset(140, 17), 12, 0.6),
      (Offset(10, 87), 11, 0.8),
      (Offset(140, 87), 11, 0.45),
      (Offset(69, 145), 12, 0.15),
      (Offset(116, 149), 10, 0.7),
    ]),
  ];
}

// ---- 구름 열기구 (200×96) ----

List<Widget> _balloon(double t) {
  // 산들바람을 타고 하늘을 천천히 오간다. 움직이는 쪽으로 살짝 기운다.
  final at = Offset(100 + 58 * _wave(t, 1), 47 + 4.5 * _wave(t, 4, 0.2) + 1.2 * _wave(t, 11));
  return [
    ..._glint(t, const [(Offset(22, 30), 12, 0.0), (Offset(182, 26), 12, 0.35), (Offset(148, 8), 10, 0.7)]),
    _sprite('balloon_${_frame(t, 16, 12)}', at, 60, 91.8, angle: 0.05 * cos(t * 2 * pi) + 0.02 * _wave(t, 7)),
  ];
}

// ---- 개구리 합창 연못 (156×76) ----

/// 개구리: 그림, 앉은 연잎의 가운데(tools/art/garden_art.py의 PADS), 너비, 때, 네 박자(4초)에 보일 장면 열여섯 개.
const _frogs = [
  ('a', Offset(39, 47), 38.0, [0, 1, 0, 2, 3, 4, 5, 4, 6, 6, 3, 5, 6, 6, 2, 0]),
  ('b', Offset(113, 45), 34.0, [0, 2, 3, 4, 5, 5, 6, 6, 0, 1, 0, 2, 3, 5, 6, 6]),
];

/// 꼬마 개구리는 여덟 박자(8초)마다 한 번 폴짝 뛴다.
const _hopper = [0, 0, 1, 0, 2, 3, 4, 5, 6, 6, 2, 3, 4, 5, 6, 6, 0, 1, 0, 0, 7, 8, 9, 7, 0, 0, 2, 4, 5, 6, 6, 0];

List<Widget> _frogPond(double t) {
  Widget frog(String kind, Offset pad, double w, int k, [double up = 0]) =>
      _sprite('frog_${kind}_$k', pad - Offset(0, w * 0.386 + up), w, w * 42 / 44);
  // 입을 벌려 노래하는 동안 음표가 올라간다.
  Widget? note(int kind, Offset from, double u, double side) =>
      u < 0 || u >= 1
          ? null
          : _sprite(
            'note_$kind',
            from + Offset(side * (4 + 10 * u) + 2.4 * sin(u * 9), -30 * u),
            12,
            12,
            opacity: min(1, min(u * 6, (1 - u) * 2.4)),
          );
  final four = (t * 6) % 1 * 16, eight = (t * 3) % 1 * 32;
  final hop = ((eight - 21) / 2).clamp(0.0, 1.0);
  final splash = (eight - 23) / 4;
  return [
    for (final (at, w, start) in const [
      (Offset(66, 53), 26.0, 0.1),
      (Offset(92, 47), 22.0, 0.45),
      (Offset(30, 60), 20.0, 0.75),
    ])
      if (_frame(t, 7, 16, start) case final k when k < 8) _sprite('ripple_$k', at, w, w * 26 / 60, opacity: 0.8),
    if (splash >= 0 && splash < 1) _sprite('ripple_${(splash * 8).floor()}', const Offset(78, 62), 58, 25),
    for (final (kind, pad, w, song) in _frogs) frog(kind, pad, w, song[four.floor() % 16]),
    frog('c', const Offset(78, 60), 30, _hopper[eight.floor() % 32], 26 * 4 * hop * (1 - hop)),
    ...[
      note(0, const Offset(34, 18), (four - 8) / 6, -1),
      note(0, const Offset(46, 18), (four - 12) / 4, 1),
      note(1, const Offset(118, 18), (four - 6) / 6, 1),
      note(1, const Offset(108, 20), (four - 13) / 3, -1),
      note(2, const Offset(80, 36), (eight - 8) / 6, 1),
      note(2, const Offset(76, 36), (eight - 14) / 6, -1),
    ].nonNulls,
  ];
}

// ---- 꽃 그네 (136×150) ----

/// 아치에서 떨어지는 꽃잎: 자리, 옆으로 흐르는 폭, 크기, 때, 한 바퀴에 떨어지는 횟수.
const _archPetals = [
  (Offset(36, 26), -22.0, 7.5, 0.0, 4),
  (Offset(70, 20), 18.0, 7.0, 0.4, 5),
  (Offset(104, 28), 24.0, 7.5, 0.7, 4),
];

List<Widget> _flowerSwing(double t) => [
  _sprite('gswing_${_frame(t, 9, 24)}', const Offset(68, 75), 136, 150),
  for (final (from, drift, size, at, times) in _archPetals)
    () {
      final u = (t * times + at) % 1;
      return _sprite(
        'petal_${_frame(t, times * 5, 8, at)}',
        from + Offset(drift * u + 6 * sin(u * 4 * pi + at * 9), (142 - from.dy) * u),
        size,
        size,
        opacity: min(1, min(u * 7, (1 - u) * 5)),
      );
    }(),
];

// ---- 나비 튤립밭 (136×62) ----

/// 나비: 그림, 너비, 노니는 곳, 폭, 높이, 도는 횟수(가로·세로), 때.
const _tulipFlies = [
  ('a', 21.0, Offset(62, 6), 54.0, 13.0, 2, 5, 0.0),
  ('b', 18.0, Offset(76, 12), 48.0, 16.0, 3, 4, 0.45),
];

List<Widget> _tulips(double t) => [
  _sprite('tulip_${_frame(t, 11, 16)}', const Offset(68, 31), 136, 62),
  for (final (kind, size, home, w, h, fx, fy, start) in _tulipFlies)
    () {
      Offset at(double t) {
        final a = (t + start) * 2 * pi;
        return home + Offset(w * sin(a * fx), h * sin(a * fy + 0.8) + 2 * sin(a * 37));
      }

      return _sprite(
        'bfly_${kind}_${_frame(t, 50, 8, start)}',
        at(t),
        size,
        size * 0.9,
        flip: at(t + 0.002).dx < at(t).dx,
      );
    }(),
];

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
