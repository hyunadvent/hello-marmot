import 'package:flutter/material.dart';

import '../app/app_constants.dart';
import '../app/palette.dart';
import '../app/theme.dart';
import '../app/widgets/widgets.dart';
import '../art/marmot_sprite.dart';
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
      // 막대가 눈에 보이도록 아주 잠깐 쉰다.
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    if (!mounted) return;
    setState(() {
      _target = 1;
      _label = '준비 끝!';
    });
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (mounted) widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GridBackdrop(
        grassHeight: 90,
        child: SafeArea(
          child: Column(
            children: [
              const Spacer(flex: 3),
              const OutlinedText(AppConstants.appName, fontSize: 40, fill: Palette.riceCracker),
              const SizedBox(height: 8),
              const Text('풀밭으로 가는 중이에요', style: AppText.sub),
              const Spacer(flex: 3),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: _target),
                  duration: const Duration(milliseconds: 400),
                  curve: Curves.easeOut,
                  builder: (_, v, __) => GrassProgressBar(progress: v),
                ),
              ),
              const SizedBox(height: 14),
              Text(_label, style: AppText.body),
              const SizedBox(height: 140),
            ],
          ),
        ),
      ),
    );
  }
}

/// 잔디 위를 마멋이 걸어가는 진행 막대.
class GrassProgressBar extends StatelessWidget {
  const GrassProgressBar({super.key, required this.progress});
  final double progress;

  @override
  Widget build(BuildContext context) {
    const spriteH = 56.0;
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      final x = (w - spriteH) * progress.clamp(0.0, 1.0);
      return SizedBox(
        height: spriteH + 24,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 22,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Palette.dirtLight,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: Palette.outline, width: 3.5),
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: progress.clamp(0.0, 1.0),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Palette.grass,
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: x,
              bottom: 8,
              child: const MarmotSprite(pose: MarmotPose.idle, height: spriteH),
            ),
          ],
        ),
      );
    });
  }
}
