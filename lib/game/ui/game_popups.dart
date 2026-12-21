import 'package:flutter/material.dart';

import '../../app/palette.dart';
import '../../app/widgets/widgets.dart';
import '../../art/art_assets.dart';
import '../../art/marmot_sprite.dart';
import '../../services/audio_service.dart';
import '../engine/engine.dart';
import 'hud.dart';

const _jua = TextStyle(fontFamily: 'Jua');

Widget _juaWrap(Widget w) => DefaultTextStyle.merge(style: _jua, child: w);

enum PauseChoice { resume, retry, settings, toMap }

enum FailChoice { revive, retry, toMap }

/// 결과 팝업에서 고른 것.
enum ResultChoice { next, retry, toMap }

/// 일시정지(계속 · 다시 · 설정 · 지도로).
Future<PauseChoice> showPausePopup(BuildContext context, {bool tutorial = false}) async {
  final r = await showMarmotPopup<PauseChoice>(
    context,
    title: '잠깐 쉬어요',
    barrierDismissible: false,
    child: _juaWrap(
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const MarmotSprite(pose: MarmotPose.sleeping, height: 70),
          const SizedBox(height: 6),
          Text(tutorial ? '튜토리얼을 잠깐 멈췄어요.' : '판은 그대로 기다리고 있어요.', style: _jua.copyWith(fontSize: 17)),
        ],
      ),
    ),
    actions:
        (ctx) => [
          _juaWrap(
            PrimaryButton(
              label: '계속하기',
              height: 54,
              fontSize: 22,
              onPressed: () => Navigator.pop(ctx, PauseChoice.resume),
            ),
          ),
          _juaWrap(SecondaryButton(label: '처음부터 다시', onPressed: () => Navigator.pop(ctx, PauseChoice.retry))),
          _juaWrap(
            SecondaryButton(label: '설정', green: false, onPressed: () => Navigator.pop(ctx, PauseChoice.settings)),
          ),
          _juaWrap(
            SecondaryButton(
              label: tutorial ? '튜토리얼 그만하기' : '지도로',
              green: false,
              onPressed: () => Navigator.pop(ctx, PauseChoice.toMap),
            ),
          ),
        ],
  );
  return r ?? PauseChoice.resume;
}

/// 클리어 결과(별 · 점수 내역 · 다음/다시/지도).
Future<ResultChoice> showResultPopup(
  BuildContext context, {
  required int stars,
  required ScoreBreakdown score,
  required int seconds,
  required int parSeconds,
  required bool hasNext,
  String nextLabel = '다음 판',
}) async {
  final r = await showMarmotPopup<ResultChoice>(
    context,
    title: '모두 재웠어요!',
    barrierDismissible: false,
    child: _juaWrap(_ResultBody(stars: stars, score: score, seconds: seconds, parSeconds: parSeconds)),
    actions:
        (ctx) => [
          if (hasNext)
            _juaWrap(
              PrimaryButton(
                label: nextLabel,
                height: 54,
                fontSize: 22,
                onPressed: () => Navigator.pop(ctx, ResultChoice.next),
              ),
            ),
          Row(
            children: [
              Expanded(
                child: _juaWrap(SecondaryButton(label: '다시', onPressed: () => Navigator.pop(ctx, ResultChoice.retry))),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _juaWrap(
                  SecondaryButton(label: '지도', green: false, onPressed: () => Navigator.pop(ctx, ResultChoice.toMap)),
                ),
              ),
            ],
          ),
        ],
  );
  return r ?? ResultChoice.toMap;
}

class _ResultBody extends StatefulWidget {
  const _ResultBody({required this.stars, required this.score, required this.seconds, required this.parSeconds});
  final int stars;
  final ScoreBreakdown score;
  final int seconds;
  final int parSeconds;

  @override
  State<_ResultBody> createState() => _ResultBodyState();
}

class _ResultBodyState extends State<_ResultBody> {
  int _shown = 0;

  @override
  void initState() {
    super.initState();
    _next();
  }

  Future<void> _next() async {
    for (var i = 0; i < widget.stars; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (!mounted) return;
      setState(() => _shown = i + 1);
      AudioService.instance.playSfx(Sfx.star);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.score;
    Widget line(String label, int v, {bool bold = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(
        children: [
          Text(label, style: _jua.copyWith(fontSize: bold ? 19 : 15, color: bold ? Palette.outline : Palette.textSub)),
          const Spacer(),
          Text(
            bold ? '$v' : (v >= 0 ? '+$v' : '$v'),
            style: _jua.copyWith(
              fontSize: bold ? 22 : 15,
              color: bold ? Palette.outline : (v < 0 ? Palette.heart : Palette.grassDark),
            ),
          ),
        ],
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < 3; i++)
              Padding(
                padding: EdgeInsets.only(bottom: i == 1 ? 10 : 0, left: 2, right: 2),
                child: AnimatedScale(
                  scale: i < _shown ? 1 : 0.8,
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutBack,
                  child: Image.asset(i < _shown ? ArtAssets.starFull : ArtAssets.starEmpty, width: i == 1 ? 60 : 48),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        const MarmotSprite(pose: MarmotPose.victory, height: 80),
        const SizedBox(height: 8),
        line('정확히 먹인 마멋', s.fedPoints),
        if (s.calmPenalty != 0) line('진정시킨 마멋', -s.calmPenalty.abs()),
        if (s.fleePenalty != 0) line('도망간 마멋', -s.fleePenalty.abs()),
        line('남은 하트', s.heartBonus),
        if (widget.parSeconds > 0)
          line('시간 ${formatTime(widget.seconds)} / 기준 ${formatTime(widget.parSeconds)}', s.timeBonus),
        const Divider(color: Palette.gridLine, thickness: 2, height: 10),
        line('점수', s.total, bold: true),
      ],
    );
  }
}

/// 실패(광고 보고 하트 1개로 이어 하기 · 다시 · 지도).
Future<FailChoice> showFailPopup(BuildContext context, {required bool canRevive}) async {
  final r = await showMarmotPopup<FailChoice>(
    context,
    title: '하트를 모두 잃었어요',
    barrierDismissible: false,
    child: _juaWrap(
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const MarmotSprite(pose: MarmotPose.fleeing, height: 76),
          const SizedBox(height: 6),
          Text(
            canRevive ? '광고를 보면 하트 1개로\n이어서 할 수 있어요(판마다 한 번).' : '마멋들이 모두 도망갔어요.\n다시 해 볼까요?',
            textAlign: TextAlign.center,
            style: _jua.copyWith(fontSize: 16),
          ),
        ],
      ),
    ),
    actions:
        (ctx) => [
          if (canRevive)
            _juaWrap(
              PrimaryButton(
                label: '광고 보고 이어 하기',
                icon: Icons.favorite_rounded,
                height: 54,
                fontSize: 19,
                onPressed: () => Navigator.pop(ctx, FailChoice.revive),
              ),
            ),
          Row(
            children: [
              Expanded(
                child: _juaWrap(SecondaryButton(label: '다시', onPressed: () => Navigator.pop(ctx, FailChoice.retry))),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _juaWrap(
                  SecondaryButton(label: '지도', green: false, onPressed: () => Navigator.pop(ctx, FailChoice.toMap)),
                ),
              ),
            ],
          ),
        ],
  );
  return r ?? FailChoice.toMap;
}
