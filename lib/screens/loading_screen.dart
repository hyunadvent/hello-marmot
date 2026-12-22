import 'package:flutter/material.dart';

import '../app/widgets/widgets.dart';
import '../art/marmot_sprite.dart';
import '../services/boot_splash.dart';
import '../services/loading_task.dart';

/// 로딩 화면. [tasks]를 차례로 실행하며 무게에 따라 진행 막대를 채운다.
/// 모두 끝나면 [onDone]을 부른다.
class LoadingScreen extends StatefulWidget {
  const LoadingScreen({super.key, required this.tasks, required this.onDone});

  final List<LoadingTask> tasks;
  final VoidCallback onDone;

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen> {
  double _target = 0;
  String _label = '준비하는 중';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  Future<void> _run() async {
    final total = widget.tasks.fold<int>(0, (a, t) => a + t.weight);
    var done = 0;
    for (final task in widget.tasks) {
      if (!mounted) return;
      setState(() => _label = task.name);
      try {
        await task.run(context);
      } catch (e) {
        debugPrint('로딩 작업 실패(${task.name}): $e');
      }
      done += task.weight;
      if (!mounted) return;
      setState(() => _target = total == 0 ? 1 : done / total);
      // 막대가 눈에 보이도록 아주 잠깐 쉰다(웹은 HTML 첫 화면이 덮고 있어 쉴 필요가 없다).
      if (!BootSplash.active) await Future<void>.delayed(const Duration(milliseconds: 120));
    }
    if (!mounted) return;
    setState(() {
      _target = 1;
      _label = '준비 끝!';
    });
    if (!BootSplash.active) await Future<void>.delayed(const Duration(milliseconds: 300));
    if (mounted) widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Wood.meadowColor,
      body: MeadowBackdrop(
        child: SafeArea(
          child: Column(
            children: [
              const Spacer(flex: 3),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 34),
                child: Image.asset(Wood.logo, fit: BoxFit.contain),
              ),
              const SizedBox(height: 14),
              const Text(
                '풀밭으로 가는 중이에요',
                style: TextStyle(color: Color(0xFFFFF8EA), fontSize: 18, shadows: Wood.outlineShadows),
              ),
              const Spacer(flex: 3),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 26),
                child: WoodBox(
                  radius: 26,
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: _target),
                        duration: const Duration(milliseconds: 400),
                        curve: Curves.easeOut,
                        builder: (_, v, __) => GrassProgressBar(progress: v),
                      ),
                      const SizedBox(height: 10),
                      Text(_label, style: const TextStyle(color: Wood.text, fontSize: 17)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 26),
              SizedBox(
                height: 60,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Image.asset(Wood.decoMushrooms, height: 40),
                    Image.asset(Wood.decoClover, height: 26),
                    Image.asset(Wood.decoSprout, height: 30),
                    Image.asset(Wood.decoDandelion, height: 54),
                  ],
                ),
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }
}

/// 모래 홈 위로 잔디가 차오르고 마멋이 그 위를 걸어가는 진행 막대.
class GrassProgressBar extends StatelessWidget {
  const GrassProgressBar({super.key, required this.progress});
  final double progress;

  @override
  Widget build(BuildContext context) {
    const spriteH = 56.0;
    const barH = 24.0;
    final p = progress.clamp(0.0, 1.0);
    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth;
        final x = (w - spriteH) * p;
        return SizedBox(
          height: spriteH + barH - 6,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: barH,
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE6CB98),
                    borderRadius: BorderRadius.circular(barH / 2),
                    border: Border.all(color: Wood.outline, width: 2),
                    boxShadow: const [BoxShadow(color: Wood.rimShade, offset: Offset(0, 2))],
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: p,
                      heightFactor: 1,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(barH),
                          border: Border.all(color: const Color(0xFF6E9A38), width: 1.2),
                          gradient: const LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0xFFC6E284), Color(0xFF9CC75A), Color(0xFF86B348)],
                            stops: [0, 0.5, 1],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(left: x, bottom: barH - 10, child: const MarmotSprite(pose: MarmotPose.idle, height: spriteH)),
            ],
          ),
        );
      },
    );
  }
}
