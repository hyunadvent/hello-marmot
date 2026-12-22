import 'dart:math';

import 'package:flutter/material.dart';

import '../../art/art_assets.dart';

/// [serial]이 바뀔 때마다 자식을 짧게 흔든다. 자식의 상태는 그대로 둔다(판 흔들기).
class Shaker extends StatefulWidget {
  const Shaker({super.key, required this.serial, required this.child});
  final int serial;
  final Widget child;

  @override
  State<Shaker> createState() => _ShakerState();
}

class _ShakerState extends State<Shaker> with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 420), value: 1);
  }

  @override
  void didUpdateWidget(Shaker old) {
    super.didUpdateWidget(old);
    if (old.serial != widget.serial) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder:
        (_, child) => Transform.translate(offset: Offset(sin(_c.value * pi * 6) * (1 - _c.value) * 6, 0), child: child),
    child: widget.child,
  );
}

/// 하트를 잃은 순간 화면 가장자리가 붉게 물들었다 사라진다. [serial]이 0이면 아무것도 없다.
class HurtFlash extends StatelessWidget {
  const HurtFlash({super.key, required this.serial});
  final int serial;

  @override
  Widget build(BuildContext context) {
    if (serial == 0) return const SizedBox.shrink();
    return IgnorePointer(
      child: TweenAnimationBuilder<double>(
        key: ValueKey(serial),
        tween: Tween(begin: 1, end: 0),
        duration: const Duration(milliseconds: 650),
        curve: Curves.easeOut,
        builder: (_, v, child) => v == 0 ? const SizedBox.shrink() : Opacity(opacity: v, child: child),
        child: const DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              radius: 1.1,
              colors: [Color(0x00D0533F), Color(0x00D0533F), Color(0x66D0533F)],
              stops: [0, 0.55, 1],
            ),
          ),
          child: SizedBox.expand(),
        ),
      ),
    );
  }
}

/// 틀린 칸에서 하트가 떠오르며 사라진다. 칸 [size] 크기 자리에 얹는다.
class LostHeart extends StatelessWidget {
  const LostHeart({super.key, required this.size});
  final double size;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 1000),
        builder: (_, v, child) {
          if (v == 1) return const SizedBox.shrink();
          final rise = Curves.easeOut.transform(v) * size * 1.1;
          return Opacity(
            opacity: v < 0.6 ? 1 : (1 - v) / 0.4,
            child: Transform.translate(
              offset: Offset(0, -rise),
              child: Transform.scale(scale: Curves.easeOutBack.transform(min(1, v * 4)), child: child),
            ),
          );
        },
        child: Stack(
          alignment: Alignment.center,
          children: [
            Image.asset(ArtAssets.heartFull, width: size * 0.7),
            Text(
              '-1',
              style: TextStyle(
                fontFamily: 'Jua',
                fontSize: size * 0.32,
                height: 1,
                color: const Color(0xFFFFF8EA),
                shadows: const [Shadow(color: Color(0xAA5C2A1E), offset: Offset(0, 1.5))],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
