import 'dart:math';

import 'package:flutter/material.dart';

import '../../app/widgets/outlined_text.dart';
import '../../app/widgets/sun_rays.dart';

/// 판을 다 깬 순간 화면 가운데에 쾅 뜨는 큰 글자. 글자가 하나씩 통통 떨어진다. 누르면 바로 넘어간다.
class ClearBanner extends StatefulWidget {
  const ClearBanner({super.key, required this.perfect, required this.duration, required this.onDone});

  /// 하트를 하나도 잃지 않았는지.
  final bool perfect;
  final Duration duration;
  final VoidCallback onDone;

  @override
  State<ClearBanner> createState() => _ClearBannerState();
}

class _ClearBannerState extends State<ClearBanner> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: widget.duration);
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _c.forward().whenComplete(_finish);
  }

  void _finish() {
    if (_finished || !mounted) return;
    _finished = true;
    widget.onDone();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = widget.perfect ? '완벽해요!' : '다 찾았어요!';
    final sub = widget.perfect ? '한 번도 틀리지 않았어요' : '마멋이 모두 배불러요';
    final chars = text.characters.toList();
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _finish,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final ms = _c.value * widget.duration.inMilliseconds;
          final show = (ms / 200).clamp(0.0, 1.0);
          final hide = ((widget.duration.inMilliseconds - ms) / 180).clamp(0.0, 1.0);
          // 그늘은 결과 창이 뜰 때까지 남고, 글자만 먼저 사라진다.
          return ColoredBox(
            color: Color.fromRGBO(64, 42, 24, 0.35 * show + 0.25 * (1 - hide)),
            child: Center(
              child: Opacity(
                opacity: min(show, hide),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Transform.scale(
                        scale: 0.5 + 0.5 * Curves.easeOutBack.transform(show),
                        child: const SunRays(size: 390),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (var i = 0; i < chars.length; i++)
                                () {
                                  final t = ((ms - 60 - i * 70) / 420).clamp(0.0, 1.0);
                                  return Opacity(
                                    opacity: min(1, t * 5),
                                    child: Transform.translate(
                                      offset: Offset(0, -90 * (1 - Curves.bounceOut.transform(t))),
                                      child: Transform.rotate(
                                        angle: (i.isEven ? -0.05 : 0.05),
                                        child: OutlinedText(
                                          chars[i],
                                          fontSize: 58,
                                          strokeWidth: 13,
                                          stroke: const Color(0xFF6B4527),
                                          fill: widget.perfect ? const Color(0xFFFFD25E) : const Color(0xFFFFF8EA),
                                        ),
                                      ),
                                    ),
                                  );
                                }(),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Opacity(
                            opacity: ((ms - 620) / 200).clamp(0.0, 1.0),
                            child: OutlinedText(sub, fontSize: 21, strokeWidth: 6, stroke: const Color(0xFF6B4527)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
