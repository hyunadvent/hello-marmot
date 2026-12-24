import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// 알갱이 모양.
enum SparkShape { blade, crumb, star, heart, paper, ring }

/// 튀는 알갱이 하나. 위치는 [SparkLayer]의 왼쪽 위 기준 pt, 시간은 초.
class Spark {
  Spark({
    required this.at,
    this.velocity = Offset.zero,
    this.gravity = 0,
    this.life = 0.6,
    this.delay = 0,
    this.size = 6,
    this.spin = 0,
    this.angle = 0,
    required this.color,
    required this.shape,
  });

  final Offset at;
  final Offset velocity;
  final double gravity, life, delay, size, spin, angle;
  final Color color;
  final SparkShape shape;
  double _age = 0;
}

/// 떠오르는 칭찬 글자 하나("좋아요!" 등). 통 튀어나왔다가 떠오르며 사라진다.
class SparkText {
  SparkText(this.text, {required this.at, required this.size, required this.color, this.delay = 0, this.life = 0.95}) {
    TextPainter make(Paint p) => TextPainter(
      text: TextSpan(text: text, style: TextStyle(fontFamily: 'Jua', fontSize: size, height: 1, foreground: p)),
      textDirection: TextDirection.ltr,
    )..layout();
    Paint line(double w, Color c) =>
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w
          ..strokeJoin = StrokeJoin.round
          ..color = c;
    _layers = [
      make(line(size * 0.36, const Color(0xFF5E3E26))),
      make(line(size * 0.16, const Color(0xFFFFF8EA))),
      make(Paint()..color = color),
    ];
  }

  final String text;
  final Offset at;
  final double size, delay, life;
  final Color color;
  late final List<TextPainter> _layers;
  double _age = 0;

  double get width => _layers.first.width;
}

/// 알갱이를 뿌리는 손잡이. [SparkLayer]에 끼워 쓴다.
class SparkController extends ChangeNotifier {
  final List<Spark> _sparks = [];
  final List<SparkText> _texts = [];
  VoidCallback? _wake;
  final Random random = Random();

  /// 한 번에 살아 있는 알갱이 수의 한도(느린 폰에서도 끊기지 않게).
  static const maxAlive = 260;

  bool get isEmpty => _sparks.isEmpty && _texts.isEmpty;

  void add(Iterable<Spark> s) {
    _sparks.addAll(s.take(max(0, maxAlive - _sparks.length)));
    _wake?.call();
  }

  void say(SparkText t) {
    _texts.add(t);
    _wake?.call();
  }

  /// 떠 있던 글자를 얼른 거둔다(새 글자와 겹치지 않게).
  void hush() {
    _texts.removeWhere((t) => t._age < t.delay);
    for (final t in _texts) {
      t._age = max(t._age, t.delay + t.life * 0.8);
    }
  }

  void clear() {
    _sparks.clear();
    _texts.clear();
    notifyListeners();
  }

  double between(double a, double b) => a + random.nextDouble() * (b - a);

  /// [at]에서 사방으로 퍼지는 반짝이와 테.
  void burst(Offset at, {double reach = 60, int count = 12, double delay = 0, bool ring = true, List<Color>? colors}) {
    final cs = colors ?? const [Color(0xFFFFD766), Color(0xFFFFF0B8), Color(0xFFF6B64B)];
    add([
      if (ring)
        Spark(at: at, life: 0.42, delay: delay, size: reach, color: const Color(0xFFFFE79A), shape: SparkShape.ring),
      for (var i = 0; i < count; i++)
        () {
          final a = 2 * pi * (i + random.nextDouble() * 0.7) / count;
          final v = reach * between(1.5, 2.6);
          return Spark(
            at: at,
            velocity: Offset(cos(a) * v, sin(a) * v),
            gravity: reach * 0.8,
            life: between(0.45, 0.8),
            delay: delay,
            size: reach * between(0.09, 0.2),
            spin: between(-4, 4),
            color: cs[i % cs.length],
            shape: SparkShape.star,
          );
        }(),
    ]);
  }

  void _step(double dt) {
    for (final s in _sparks) {
      s._age += dt;
    }
    for (final t in _texts) {
      t._age += dt;
    }
    _sparks.removeWhere((s) => s._age >= s.delay + s.life);
    _texts.removeWhere((t) => t._age >= t.delay + t.life);
    notifyListeners();
  }
}

/// 알갱이가 그려지는 투명한 겹. 터치를 받지 않고, 알갱이가 없으면 쉰다.
class SparkLayer extends StatefulWidget {
  const SparkLayer({super.key, required this.controller});
  final SparkController controller;

  @override
  State<SparkLayer> createState() => _SparkLayerState();
}

class _SparkLayerState extends State<SparkLayer> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((now) {
      // 화면이 멈췄다 돌아와도 한 번에 건너뛰지 않게 한다.
      final dt = min(0.05, (now - _last).inMicroseconds / 1e6);
      _last = now;
      widget.controller._step(dt);
      if (widget.controller.isEmpty) _ticker.stop();
    });
    widget.controller._wake = _start;
    if (!widget.controller.isEmpty) _start();
  }

  void _start() {
    if (_ticker.isActive || !mounted) return;
    _last = Duration.zero;
    _ticker.start();
  }

  @override
  void didUpdateWidget(SparkLayer old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller._wake = null;
      widget.controller._wake = _start;
    }
  }

  @override
  void dispose() {
    widget.controller._wake = null;
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(child: CustomPaint(painter: _SparkPainter(widget.controller), size: Size.infinite)),
  );
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.c) : super(repaint: c);
  final SparkController c;

  static const _line = Color(0xFF7C6A35);

  static final Path _blade =
      Path()
        ..moveTo(0, -1.3)
        ..quadraticBezierTo(0.75, 0, 0, 1.3)
        ..quadraticBezierTo(-0.55, 0.1, 0, -1.3)
        ..close();
  static final Path _star =
      Path()
        ..moveTo(0, -1)
        ..quadraticBezierTo(0.14, -0.14, 1, 0)
        ..quadraticBezierTo(0.14, 0.14, 0, 1)
        ..quadraticBezierTo(-0.14, 0.14, -1, 0)
        ..quadraticBezierTo(-0.14, -0.14, 0, -1)
        ..close();
  static final Path _heart =
      Path()
        ..moveTo(0, 0.9)
        ..cubicTo(-1.5, -0.2, -0.8, -1.2, 0, -0.4)
        ..cubicTo(0.8, -1.2, 1.5, -0.2, 0, 0.9)
        ..close();

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint();
    final stroke =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round;
    for (final s in c._sparks) {
      final age = s._age - s.delay;
      if (age < 0) continue;
      final t = age / s.life;
      final fade = ((1 - t) / 0.35).clamp(0.0, 1.0);
      if (s.shape == SparkShape.ring) {
        final r = s.size * (0.35 + 0.65 * Curves.easeOutCubic.transform(t));
        canvas.drawCircle(
          s.at,
          r,
          stroke
            ..strokeWidth = s.size * 0.16 * (1 - t)
            ..color = s.color.withValues(alpha: (1 - t) * 0.9),
        );
        continue;
      }
      // 공기에 부딪혀 처음에 빠르고 금세 느려진다.
      final drag = (1 - exp(-3.2 * age)) / 3.2;
      final p = s.at + s.velocity * drag + Offset(0, 0.5 * s.gravity * age * age);
      final grow = s.shape == SparkShape.star ? sin(pi * min(1, t * 0.9 + 0.1)) : min(1.0, age / 0.05);
      canvas
        ..save()
        ..translate(p.dx, p.dy)
        ..rotate(s.angle + s.spin * age)
        ..scale(s.size * grow);
      fill.color = s.color.withValues(alpha: fade);
      stroke.color = _line.withValues(alpha: fade * 0.85);
      switch (s.shape) {
        case SparkShape.blade:
          stroke.strokeWidth = 0.2;
          canvas
            ..drawPath(_blade, stroke)
            ..drawPath(_blade, fill);
        case SparkShape.crumb:
          stroke.strokeWidth = 0.4;
          final r = RRect.fromRectAndRadius(const Rect.fromLTRB(-0.7, -0.6, 0.7, 0.6), const Radius.circular(0.45));
          canvas
            ..drawRRect(r, stroke)
            ..drawRRect(r, fill);
        case SparkShape.star:
          canvas.drawPath(_star, fill);
        case SparkShape.heart:
          stroke.strokeWidth = 0.3;
          canvas
            ..drawPath(_heart, stroke)
            ..drawPath(_heart, fill);
        case SparkShape.paper:
          canvas
            ..scale(1, 0.3 + 0.7 * cos(age * 11 + s.angle).abs())
            ..drawRRect(
              RRect.fromRectAndRadius(const Rect.fromLTRB(-0.6, -0.9, 0.6, 0.9), const Radius.circular(0.2)),
              fill,
            );
        case SparkShape.ring:
          break;
      }
      canvas.restore();
    }
    for (final t in c._texts) {
      final age = t._age - t.delay;
      if (age < 0) continue;
      final k = age / t.life;
      final pop = Curves.elasticOut.transform(min(1, age / 0.5));
      final fade = ((1 - k) / 0.25).clamp(0.0, 1.0);
      final w = t._layers.first.width, h = t._layers.first.height;
      final x = t.at.dx, y = t.at.dy - Curves.easeOut.transform(k) * t.size * 0.9;
      canvas
        ..save()
        ..translate(x, y)
        ..scale(0.3 + 0.7 * pop);
      if (fade < 1) {
        canvas.saveLayer(
          Rect.fromCenter(center: Offset.zero, width: w + t.size, height: h + t.size),
          Paint()..color = Colors.white.withValues(alpha: fade),
        );
      }
      for (final l in t._layers) {
        l.paint(canvas, Offset(-w / 2, -h / 2));
      }
      if (fade < 1) canvas.restore();
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_SparkPainter old) => old.c != c;
}
