import 'dart:math';

import 'package:flutter/material.dart';

const _img = 'assets/images/burrow';

/// 반딧불 유리등의 한가운데(방 그림 390×480 좌표). 병 입구는 이보다 위에 있다.
const _jar = Offset(196, 94);
const _mouth = Offset(196, 62);

/// 효과가 한 바퀴 도는 시간. 모든 움직임이 이 안에서 딱 맞게 이어져 튀지 않는다.
const _loop = Duration(seconds: 24);

/// 유리등이 숨 쉬듯 방을 비추는 빛. 가구 위, 마멋 뒤에 둔다.
class LampGlow extends StatelessWidget {
  const LampGlow({super.key});

  @override
  Widget build(BuildContext context) => _Loop(
    builder: (t) {
      final v = 0.5 + 0.5 * sin(t * 2 * pi * 8);
      return Stack(
        clipBehavior: Clip.none,
        children: [_glow(_jar, 290 + 26 * v, 0.6 + 0.3 * v), _glow(const Offset(196, 408), 290, 0.3 + 0.16 * v, 0.36)],
      );
    },
  );
}

/// 병에서 나와 방 안을 날아다니다가 돌아가는 반딧불이들.
class Fireflies extends StatelessWidget {
  const Fireflies({super.key});

  // 저마다 노니는 곳(가운데), 너비, 높이, 떠나는 때(0~1), 도는 횟수(가로·세로), 크기.
  static const _flies = [
    _Fly(Offset(110, 214), 46, 34, 0.00, 3, 4, 25),
    _Fly(Offset(292, 246), 44, 40, 0.14, 4, 3, 23),
    _Fly(Offset(196, 296), 96, 26, 0.29, 3, 5, 26),
    _Fly(Offset(104, 330), 40, 36, 0.45, 5, 4, 21),
    _Fly(Offset(280, 130), 40, 26, 0.60, 4, 5, 22),
    _Fly(Offset(286, 352), 40, 30, 0.76, 3, 4, 24),
  ];

  @override
  Widget build(BuildContext context) => _Loop(
    builder: (t) {
      final all = <Widget>[];
      for (final f in _flies) {
        final p = f.at(t);
        final v = f.at(t + 0.002) - p;
        final out = f.away(t);
        // 병 속에 있을 때는 작고 흐리게.
        final size = f.size * (0.5 + 0.5 * out);
        final blink = 0.62 + 0.38 * sin((t * 20 + f.start * 7) * 2 * pi);
        // 지나온 길에 남는 빛 자취.
        for (var n = 6; n >= 1; n--) {
          final q = f.at((t - n * 0.0042) % 1);
          all.add(_glow(q, size * (0.95 - n * 0.1), (0.95 - n * 0.13) * blink * out));
        }
        all
          ..add(_glow(p, size * (3.4 + 1.2 * blink), 0.6 + 0.4 * blink))
          ..add(_glow(p, size * 1.7, 0.5 + 0.5 * blink))
          ..add(
            Positioned(
              left: p.dx - size / 2,
              top: p.dy - size / 2,
              width: size,
              height: size,
              child: Transform.flip(
                flipX: v.dx < 0,
                child: Transform.rotate(
                  angle: (v.dy * 0.12).clamp(-0.4, 0.4),
                  child: Image.asset(
                    // 올림 → 펼침 → 내림 → 펼침
                    '$_img/fly_${const [0, 1, 2, 1][((t + f.start) * 24 * 16).floor() % 4]}.webp',
                    gaplessPlayback: true,
                    filterQuality: FilterQuality.medium,
                  ),
                ),
              ),
            ),
          );
      }
      return Stack(clipBehavior: Clip.none, children: all);
    },
  );
}

Widget _glow(Offset at, double size, double opacity, [double flat = 1]) => Positioned(
  left: at.dx - size / 2,
  top: at.dy - size * flat / 2,
  width: size,
  height: size * flat,
  child: Image.asset(
    '$_img/fly_glow.webp',
    fit: BoxFit.fill,
    opacity: AlwaysStoppedAnimation(opacity.clamp(0.0, 1.0)),
  ),
);

class _Fly {
  const _Fly(this.home, this.w, this.h, this.start, this.fx, this.fy, this.size);
  final Offset home;
  final double w, h, start, size;
  final int fx, fy;

  /// 병에서 얼마나 나와 있는지(0 병 속, 1 노니는 곳).
  double away(double t) {
    final u = (t - start) % 1;
    final v = u < 0.12 ? 0.0 : (u < 0.24 ? (u - 0.12) / 0.12 : (u < 0.88 ? 1.0 : (1 - u) / 0.12));
    return v * v * (3 - 2 * v);
  }

  Offset at(double t) {
    final a = (t + start) * 2 * pi;
    final roam = home + Offset(w * sin(a * fx), h * sin(a * fy + 1.1));
    final inside = _jar + Offset(11 * sin(a * fx * 2), 12 * sin(a * fy * 2 + 0.7));
    final k = away(t);
    // 병 입구를 지나는 둥근 길.
    final p = inside * ((1 - k) * (1 - k)) + _mouth * (2 * k * (1 - k)) + roam * (k * k);
    return p;
  }
}

/// 0~1을 [_loop] 동안 되풀이한다. 애니메이션을 끈 기기에서는 한 장면으로 멈춰 있다.
class _Loop extends StatefulWidget {
  const _Loop({required this.builder});
  final Widget Function(double t) builder;

  @override
  State<_Loop> createState() => _LoopState();
}

class _LoopState extends State<_Loop> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: _loop, value: 0.4);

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
