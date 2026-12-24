import 'dart:math';

import 'package:flutter/material.dart';

import 'sparks.dart';
import 'wood.dart';

/// 별 [count]개가 [from]에서 솟아 [to](별 알약)로 포물선을 그리며 빨려 들어간다. 좌표는 화면(전역) 기준.
void flyStars(BuildContext context, {required Offset from, required Offset to, required int count, VoidCallback? onLand}) {
  final overlay = Overlay.of(context);
  final box = overlay.context.findRenderObject()! as RenderBox;
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder:
        (_) => _Flight(
          from: box.globalToLocal(from),
          to: box.globalToLocal(to),
          count: count,
          onLand: onLand,
          onDone: entry.remove,
        ),
  );
  overlay.insert(entry);
}

class _Flight extends StatefulWidget {
  const _Flight({required this.from, required this.to, required this.count, required this.onDone, this.onLand});
  final Offset from, to;
  final int count;
  final VoidCallback onDone;
  final VoidCallback? onLand;

  @override
  State<_Flight> createState() => _FlightState();
}

class _FlightState extends State<_Flight> with SingleTickerProviderStateMixin {
  static const _each = 760, _gap = 110;
  late final int _total = _each + _gap * (widget.count - 1) + 500;
  late final _c = AnimationController(vsync: this, duration: Duration(milliseconds: _total));
  final _sparks = SparkController();
  int _landed = 0;

  @override
  void initState() {
    super.initState();
    _sparks.burst(widget.from, reach: 46, count: 10);
    _c.addListener(() {
      while (_landed < widget.count && _c.value * _total >= _each + _gap * _landed) {
        _landed++;
        _sparks.burst(widget.to, reach: 30, count: 6);
        widget.onLand?.call();
      }
    });
    _c.forward().whenComplete(widget.onDone);
  }

  @override
  void dispose() {
    _c.dispose();
    _sparks.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: _c,
      builder:
          (_, __) => Stack(
            children: [
              for (var i = 0; i < widget.count; i++)
                () {
                  final t = ((_c.value * _total - _gap * i) / _each).clamp(0.0, 1.0);
                  if (t == 0 || t == 1) return const SizedBox.shrink();
                  // 먼저 옆으로 톡 솟았다가 목적지로 빨려 든다.
                  final side = (i - (widget.count - 1) / 2) * 34;
                  final mid = widget.from + Offset(side - 20, -90);
                  final e = Curves.easeInOut.transform(t);
                  final p =
                      Offset.lerp(Offset.lerp(widget.from, mid, e), Offset.lerp(mid, widget.to, e), e)!;
                  final size = 34.0 * (t < 0.2 ? 0.5 + t * 2.5 : 1 - 0.25 * t);
                  return Positioned(
                    left: p.dx - size / 2,
                    top: p.dy - size / 2,
                    child: Transform.rotate(angle: sin(t * pi * 2) * 0.5, child: Image.asset(Wood.starFull, width: size)),
                  );
                }(),
              Positioned.fill(child: SparkLayer(controller: _sparks)),
            ],
          ),
    ),
  );
}
