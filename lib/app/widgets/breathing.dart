import 'dart:math';

import 'package:flutter/material.dart';

/// 서 있는 마멋이 숨 쉬듯 아주 조금 늘었다 줄었다 하게 한다(발밑 고정).
class Breathing extends StatefulWidget {
  const Breathing({super.key, required this.child, this.amount = 0.018, this.period = const Duration(milliseconds: 2600)});

  final Widget child;
  final double amount;
  final Duration period;

  @override
  State<Breathing> createState() => _BreathingState();
}

class _BreathingState extends State<Breathing> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: widget.period)..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final t = (1 - cos(_c.value * 2 * pi)) / 2;
        return Transform(
          alignment: Alignment.bottomCenter,
          transform: Matrix4.diagonal3Values(1 + widget.amount * 0.66 * t, 1 - widget.amount * t, 1),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}
