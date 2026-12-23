import 'dart:math';
import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';

import '../engine/engine.dart';

/// 칸 사이를 흐르는 냇물 그림. 모래 둑 → 물 → 물결 순서로 겹쳐 그리고, 끝에는 돌 두른 샘을 둔다.
/// 물결은 샘에서 판 바깥쪽으로 천천히 흘러간다. 누르기는 아래 칸으로 지나간다.
class StreamView extends StatefulWidget {
  const StreamView({super.key, required this.layout, required this.cellSize});

  final BoardLayout layout;

  /// 칸 너비(pt).
  final double cellSize;

  @override
  State<StreamView> createState() => _StreamViewState();
}

class _StreamViewState extends State<StreamView> with SingleTickerProviderStateMixin {
  late final _flow = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.disableAnimationsOf(context) ? _flow.stop() : _flow.repeat();
  }

  @override
  void dispose() {
    _flow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: CustomPaint(size: Size.infinite, painter: _StreamPainter(widget.layout, widget.cellSize, _flow)),
    ),
  );
}

class _StreamPainter extends CustomPainter {
  _StreamPainter(this.layout, this.cs, this.flow) : super(repaint: flow) {
    final pts = [for (final p in streamPath(layout, layout.stream)) Offset(p.x * cs, p.y * cs)];
    // 물길 어귀는 나무 틀에 살짝 걸친다.
    final out = pts[0] - pts[1];
    pts[0] += out / out.distance * cs * 0.07;
    spring = pts.last;
    _path = _meander(_rounded(pts));
    _metric = _path.computeMetrics().first;
  }

  final BoardLayout layout;
  final double cs;
  final Animation<double> flow;
  late final Offset spring;
  late final Path _path;
  late final PathMetric _metric;

  /// 꺾이는 곳을 둥글게 이은 물길.
  Path _rounded(List<Offset> p) {
    final path = Path()..moveTo(p[0].dx, p[0].dy);
    for (var i = 1; i < p.length - 1; i++) {
      final a = p[i - 1] - p[i], b = p[i + 1] - p[i];
      final from = p[i] + a / a.distance * cs * 0.24, to = p[i] + b / b.distance * cs * 0.24;
      path
        ..lineTo(from.dx, from.dy)
        ..quadraticBezierTo(p[i].dx, p[i].dy, to.dx, to.dy);
    }
    return path..lineTo(p.last.dx, p.last.dy);
  }

  /// 곧은 물길을 좌우로 살짝 굽이치게 한다. 칸 경계를 알아볼 수 있을 만큼만.
  Path _meander(Path straight) {
    final m = straight.computeMetrics().first;
    final path = Path();
    final n = (m.length / (cs * 0.08)).ceil();
    for (var i = 0; i <= n; i++) {
      final d = m.length * i / n, t = m.getTangentForOffset(d)!;
      final o = _side(t.position, t.vector, sin(d / cs * 2 * pi / 1.15) * 0.028);
      i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
    }
    return path;
  }

  Offset _side(Offset at, Offset along, double k) => at + Offset(-along.dy, along.dx) * k * cs;

  /// 물길을 따라 [d](어귀에서 잰 길이), 옆으로 [k]칸 떨어진 자리.
  Offset _at(double d, double k) {
    final t = _metric.getTangentForOffset(d.clamp(0, _metric.length))!;
    return _side(t.position, t.vector, k);
  }

  static const _outline = Color(0xFF7A5030);
  static const _bank = Color(0xFFF0D9A6);
  static const _bankShade = Color(0xFFCFA870);
  static const _waterDark = Color(0xFF3F97C8);
  static const _water = Color(0xFF72CBEE);
  static const _waterLight = Color(0xFFA9E4F8);
  static const _stoneDark = Color(0xFF77706E);
  static const _stone = Color(0xFFC9C4BF);
  static const _stoneLight = Color(0xFFECE8E2);
  static const _grassDark = Color(0xFF4C7F2B);
  static const _grass = Color(0xFF8CC63F);

  Paint _stroke(Color c, double w) =>
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * cs
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = c;

  @override
  void paint(Canvas canvas, Size size) {
    void layer(Color c, double w, double pool, [Offset shift = Offset.zero]) {
      canvas
        ..drawPath(shift == Offset.zero ? _path : _path.shift(shift * cs), _stroke(c, w))
        ..drawCircle(spring + shift * cs, pool * cs, Paint()..color = c);
    }

    // 둑: 테 → 모래 → 안쪽 그늘. 물: 짙은 가장자리 → 맑은 면.
    layer(_outline, 0.385, 0.285);
    layer(_bank, 0.335, 0.26);
    layer(_bankShade, 0.265, 0.225);
    layer(_waterDark, 0.24, 0.212);
    layer(_water, 0.185, 0.185, const Offset(0, 0.012));

    _ripples(canvas);
    _shore(canvas);
    _spring(canvas);
  }

  /// 물길을 따라 어귀 쪽으로 흘러가는 물결(~ 모양). 양 끝에서 스르르 나타났다 사라진다.
  void _ripples(Canvas canvas) {
    final gap = cs * 0.5, len = _metric.length;
    final n = (len / gap).ceil();
    for (var k = 0; k <= n; k++) {
      final head = (k + 1 - flow.value) * gap; // flow가 1이면 앞 물결 자리와 꼭 맞물린다
      final left = k.isEven;
      final fade = (min(head, len - cs * 0.2 - head) / (cs * 0.3)).clamp(0.0, 1.0);
      if (fade <= 0) continue;
      // 짝수·홀수 물결이 한 칸씩 밀리므로 두 모양을 섞어 그려 이음매를 없앤다.
      for (final (side, a) in [(left ? 1.0 : -1.0, 1 - flow.value), (left ? -1.0 : 1.0, flow.value)]) {
        final path = Path();
        for (var i = 0; i <= 8; i++) {
          final u = i / 8;
          final o = _at(head + (u - 0.5) * cs * 0.24, side * 0.035 + sin(u * 2 * pi) * 0.016);
          i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
        }
        final c = side > 0 ? Colors.white : _waterLight;
        canvas.drawPath(path, _stroke(c.withValues(alpha: fade * a), side > 0 ? 0.026 : 0.034));
      }
    }
  }

  /// 둑에 난 풀 포기와 조약돌. 자리는 물길 모양으로 정해져 늘 같다.
  void _shore(Canvas canvas) {
    final len = _metric.length - cs * 0.35;
    var i = 0;
    for (var d = cs * 0.38; d < len; d += cs * 0.47, i++) {
      final side = i.isEven ? 1.0 : -1.0;
      final o = _at(d, side * 0.165);
      if (i % 3 == 2) {
        _pebble(canvas, o, 0.042);
        _pebble(canvas, _at(d + cs * 0.085, side * 0.172), 0.03);
      } else {
        for (final (dx, h) in const [(-0.045, 0.085), (0.045, 0.08), (0.0, 0.125)]) {
          final tip = o + Offset(dx * 1.3, -h) * cs, base = o + Offset(dx * 0.35, 0.02) * cs;
          canvas
            ..drawLine(base, tip, _stroke(_grassDark, 0.056))
            ..drawLine(base, tip, _stroke(_grass, 0.03));
        }
      }
    }
  }

  void _pebble(Canvas canvas, Offset o, double r) {
    Rect oval(Offset c, double k) => Rect.fromCenter(center: c, width: 2.2 * k * cs, height: 1.8 * k * cs);
    canvas
      ..drawOval(oval(o, r + 0.016), Paint()..color = _stoneDark)
      ..drawOval(oval(o, r), Paint()..color = _stone)
      ..drawOval(oval(o + Offset(-r, -r) * cs * 0.25, r * 0.5), Paint()..color = _stoneLight);
  }

  /// 샘: 퐁퐁 퍼지는 동그라미와 둘레의 돌. 물길이 들어오는 쪽에는 돌을 놓지 않는다.
  void _spring(Canvas canvas) {
    for (final shift in const [0.0, 0.5]) {
      final v = (flow.value + shift) % 1;
      canvas.drawCircle(spring, cs * (0.03 + 0.13 * v), _stroke(Colors.white.withValues(alpha: 0.9 * (1 - v)), 0.026));
    }
    final inflow = _at(_metric.length - cs * 0.24, 0);
    final order = [
      for (final (deg, r) in const [
        (270.0, 0.06),
        (318.0, 0.052),
        (225.0, 0.068),
        (5.0, 0.066),
        (180.0, 0.054),
        (50.0, 0.056),
        (135.0, 0.066),
        (92.0, 0.06),
      ])
        (spring + Offset(cos(deg * pi / 180), sin(deg * pi / 180)) * cs * 0.24, r),
    ];
    for (final (o, r) in order) {
      if ((o - inflow).distance > cs * 0.17) _pebble(canvas, o, r);
    }
  }

  @override
  bool shouldRepaint(_StreamPainter old) => old.cs != cs || !identical(old.layout, layout);
}
