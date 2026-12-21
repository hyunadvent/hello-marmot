import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/app_constants.dart';
import '../app/palette.dart';
import '../app/theme.dart';
import '../app/widgets/widgets.dart';
import '../art/marmot_sprite.dart';
import '../game/game_contract.dart';
import '../services/save_service.dart';
import 'game_flow.dart';

/// 스테이지 지도: 잔디밭 위 징검다리 돌 1~12를 세로로 이어 올라가는 길.
class StageMapScreen extends StatefulWidget {
  const StageMapScreen({super.key});

  @override
  State<StageMapScreen> createState() => _StageMapScreenState();
}

class _StageMapScreenState extends State<StageMapScreen> {
  static const double _rowH = 112;
  static const double _pad = 70;
  late final ScrollController _scroll;

  @override
  void initState() {
    super.initState();
    final cur = SaveService.instance.data.currentStage;
    _scroll = ScrollController(initialScrollOffset: math.max(0, (cur - 3) * _rowH));
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  // 돌 i(1부터)의 가로 위치(-1~1).
  double _dx(int i) => math.sin(i * 1.15) * 0.6;

  Future<void> _openEndless() async {
    final d = SaveService.instance.data;
    if (!d.endlessUnlocked) {
      await showMarmotPopup<void>(
        context,
        title: '무한 모드',
        child: Text('스테이지 ${AppConstants.endlessUnlockStage}를 깨면\n열려요!'),
        actions: (ctx) => [PrimaryButton(label: '알겠어요', height: 52, fontSize: 20, onPressed: () => Navigator.pop(ctx))],
      );
      return;
    }
    final picked = await showMarmotPopup<Difficulty>(
      context,
      title: '무한 모드',
      child: const Text('판 크기를 골라 주세요'),
      actions: (ctx) => [
        for (final diff in Difficulty.values)
          PrimaryButton(
            label: '${diff.label}  ${diff.cols}x${diff.rows}',
            height: 52,
            fontSize: 19,
            onPressed: () => Navigator.pop(ctx, diff),
          ),
        SecondaryButton(label: '닫기', green: false, onPressed: () => Navigator.pop(ctx)),
      ],
    );
    if (picked != null && mounted) await GameFlow.playEndless(context, picked);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GridBackdrop(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: SaveService.instance,
            builder: (context, _) {
              final d = SaveService.instance.data;
              final cur = d.currentStage;
              final allDone = d.highestCleared >= AppConstants.stageCount;
              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                    child: Row(
                      children: [
                        RoundIconButton(
                            icon: Icons.arrow_back_rounded, size: 46, tooltip: '뒤로', onPressed: () => Navigator.of(context).pop()),
                        const SizedBox(width: 10),
                        const Text('징검다리', style: AppText.title),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: SecondaryButton(
                            label: '무한 모드',
                            icon: d.endlessUnlocked ? Icons.all_inclusive_rounded : Icons.lock_rounded,
                            height: 44,
                            fontSize: 16,
                            green: d.endlessUnlocked,
                            onPressed: _openEndless,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SecondaryButton(
                            label: '튜토리얼 다시하기',
                            height: 44,
                            fontSize: 16,
                            green: false,
                            onPressed: () => GameFlow.playTutorial(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Container(
                      margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                      decoration: BoxDecoration(
                        color: Palette.grassLight,
                        borderRadius: BorderRadius.circular(28),
                        border: Border.all(color: Palette.outline, width: 4),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: SingleChildScrollView(
                        controller: _scroll,
                        reverse: true,
                        child: LayoutBuilder(builder: (context, c) {
                          final w = c.maxWidth;
                          final h = _pad * 2 + _rowH * (AppConstants.stageCount - 1);
                          // 돌 i의 중심: 아래(1)에서 위(12)로.
                          Offset center(int i) => Offset(
                                w / 2 + _dx(i) * (w / 2 - 56),
                                h - _pad - (i - 1) * _rowH,
                              );
                          return SizedBox(
                            height: h,
                            width: w,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Positioned.fill(
                                  child: CustomPaint(
                                    painter: _PathPainter([for (var i = 1; i <= AppConstants.stageCount; i++) center(i)]),
                                  ),
                                ),
                                for (var i = 1; i <= AppConstants.stageCount; i++)
                                  Positioned(
                                    left: center(i).dx - 44,
                                    top: center(i).dy - 44,
                                    width: 88,
                                    height: 100,
                                    child: _Stone(
                                      stage: i,
                                      stars: d.stageStars[i] ?? 0,
                                      state: i <= d.highestCleared
                                          ? _StoneState.cleared
                                          : (i == cur ? _StoneState.current : _StoneState.locked),
                                      onTap: () => _tapStone(i, i <= cur),
                                    ),
                                  ),
                                Positioned(
                                  left: center(AppConstants.stageCount).dx - 100,
                                  top: 6,
                                  child: MarmotSprite(
                                    pose: allDone ? MarmotPose.victory : MarmotPose.hiding,
                                    height: 56,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> _tapStone(int stage, bool open) async {
    if (!open) {
      await showMarmotPopup<void>(
        context,
        title: '잠겨 있어요',
        child: Text('앞의 징검다리를 먼저 건너야\n스테이지 $stage에 갈 수 있어요.'),
        actions: (ctx) => [PrimaryButton(label: '알겠어요', height: 52, fontSize: 20, onPressed: () => Navigator.pop(ctx))],
      );
      return;
    }
    await GameFlow.playStage(context, stage);
  }
}

enum _StoneState { cleared, current, locked }

class _Stone extends StatelessWidget {
  const _Stone({required this.stage, required this.stars, required this.state, required this.onTap});
  final int stage;
  final int stars;
  final _StoneState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fill = switch (state) {
      _StoneState.cleared => Palette.belly,
      _StoneState.current => Palette.riceCracker,
      _StoneState.locked => Palette.dirtLight,
    };
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 72,
            height: 60,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.all(Radius.elliptical(36, 30)),
              border: Border.all(color: Palette.outline, width: 4),
              boxShadow: [
                BoxShadow(color: Palette.dirtDark.withValues(alpha: 0.5), offset: const Offset(0, 5)),
                if (state == _StoneState.current)
                  BoxShadow(color: Palette.riceCracker.withValues(alpha: 0.7), blurRadius: 14, spreadRadius: 3),
              ],
            ),
            child: state == _StoneState.locked
                ? const Icon(Icons.lock_rounded, color: Palette.dirtDark, size: 28)
                : Text('$stage',
                    style: const TextStyle(color: Palette.outline, fontSize: 28, fontWeight: FontWeight.w900)),
          ),
          const SizedBox(height: 8),
          if (state != _StoneState.locked) StarRow(filled: stars, size: 22),
        ],
      ),
    );
  }
}

class _PathPainter extends CustomPainter {
  _PathPainter(this.points);
  final List<Offset> points;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Palette.dirtLight
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round;
    // 징검다리 사이를 점선처럼 이은 발자국 길.
    for (var i = 0; i < points.length - 1; i++) {
      final a = points[i];
      final b = points[i + 1];
      const dots = 5;
      for (var k = 1; k < dots; k++) {
        final p = Offset.lerp(a, b, k / dots)!;
        canvas.drawCircle(p, k.isOdd ? 6 : 4, paint..style = PaintingStyle.fill);
      }
    }
    // 잔디 풀 장식.
    final rnd = math.Random(7);
    final tuft = Paint()..color = Palette.grassDark;
    for (var i = 0; i < 40; i++) {
      final p = Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height);
      canvas.drawCircle(p, 3 + rnd.nextDouble() * 3, tuft);
    }
  }

  @override
  bool shouldRepaint(_PathPainter old) => false;
}
