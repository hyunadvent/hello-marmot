import 'dart:math';

import 'package:flutter/material.dart';

import '../../app/format.dart';
import '../../app/widgets/widgets.dart';
import '../../art/art_assets.dart';
import '../../art/marmot_sprite.dart';
import '../../services/audio_service.dart';
import '../../services/friends.dart';
import '../../services/haptic_service.dart';
import '../../services/next_goal.dart';
import '../engine/engine.dart';
import 'game_art.dart';
import 'hud.dart';
import 'board_view.dart' show PairHeart, sniffColor;
import 'stream_view.dart';

const _jua = TextStyle(fontFamily: 'Jua');

Widget _juaWrap(Widget w) => DefaultTextStyle.merge(style: _jua, child: w);

enum PauseChoice { resume, retry, settings, toMap }

enum FailChoice { revive, retry, toMap }

/// 결과 팝업에서 고른 것.
enum ResultChoice { next, retry, toMap }

/// 일시정지(계속 · 다시 · 설정 · 지도로).
/// [streak]이 있으면 처음부터 다시 할 때 연속 성공이 끊긴다고 알려 준다.
Future<PauseChoice> showPausePopup(
  BuildContext context, {
  bool tutorial = false,
  String leaveLabel = '지도로',
  int streak = 0,
}) async {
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
          Text(tutorial ? '튜토리얼을 잠깐 멈췄어요.' : '판은 그대로 기다리고 있어요.', style: _jua.copyWith(fontSize: 17, color: Wood.text)),
          if (streak > 0)
            Text(
              '처음부터 다시 하면 연속 성공 $streak판이 끊겨요.',
              textAlign: TextAlign.center,
              style: _jua.copyWith(fontSize: 14, color: Wood.textSub),
            ),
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
              label: tutorial ? '튜토리얼 그만하기' : leaveLabel,
              green: false,
              onPressed: () => Navigator.pop(ctx, PauseChoice.toMap),
            ),
          ),
        ],
  );
  return r ?? PauseChoice.resume;
}

/// 클리어 결과(별 · 점수 내역 · 다음/다시/지도). [badge]는 점수 칸에 붙는 딱지("새 기록!" 등).
/// [goal]은 다음 목표 막대, [streak]은 이 판까지 이은 연속 성공(세지 않는 판이면 null).
Future<ResultChoice> showResultPopup(
  BuildContext context, {
  required int stars,
  required ScoreBreakdown score,
  required int seconds,
  required int parSeconds,
  required bool hasNext,
  String nextLabel = '다음 판',
  String leaveLabel = '지도로',
  String? badge,
  NextGoal? goal,
  int? streak,
  int nextStage = 1,
  String? starNote,
  String? skillNote,
  FriendStep? friendStep,
  MarmotFriend? buddy,
  List<String> missionsDone = const [],
}) async {
  final r = await showMarmotPopup<ResultChoice>(
    context,
    title: '모두 배불러요!',
    barrierDismissible: false,
    overlay: const Confetti(),
    child: _juaWrap(
      _ResultBody(
        stars: stars,
        score: score,
        seconds: seconds,
        parSeconds: parSeconds,
        badge: badge,
        goal: goal,
        streak: streak,
        nextStage: nextStage,
        starNote: starNote,
        skillNote: skillNote,
        friendStep: friendStep,
        buddy: buddy,
        missionsDone: missionsDone,
      ),
    ),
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
                child: _juaWrap(
                  SecondaryButton(label: '다시 하기', onPressed: () => Navigator.pop(ctx, ResultChoice.retry)),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _juaWrap(
                  SecondaryButton(
                    label: leaveLabel,
                    green: false,
                    onPressed: () => Navigator.pop(ctx, ResultChoice.toMap),
                  ),
                ),
              ),
            ],
          ),
        ],
  );
  return r ?? ResultChoice.toMap;
}

class _ResultBody extends StatefulWidget {
  const _ResultBody({
    required this.stars,
    required this.score,
    required this.seconds,
    required this.parSeconds,
    this.badge,
    this.goal,
    this.streak,
    required this.nextStage,
    this.starNote,
    this.skillNote,
    this.friendStep,
    this.buddy,
    this.missionsDone = const [],
  });

  /// 새 친구 쪽으로 찍은 발자국.
  final FriendStep? friendStep;

  /// 함께 기뻐해 줄 친구(없으면 손 흔드는 마멋).
  final MarmotFriend? buddy;

  /// 이 판으로 새로 다 한 오늘 할 일.
  final List<String> missionsDone;
  final int stars;
  final ScoreBreakdown score;
  final int seconds;
  final int parSeconds;
  final String? badge;
  final NextGoal? goal;
  final int? streak;
  final int nextStage;

  /// 굴 꾸미기 별을 받았을 때 알리는 한 줄.
  final String? starNote;

  /// 힌트 없이·한 번에 깨서 받은 추가 별을 알리는 말.
  final String? skillNote;

  @override
  State<_ResultBody> createState() => _ResultBodyState();
}

class _ResultBodyState extends State<_ResultBody> {
  int _shown = 0;

  /// 별이 다 뜬 뒤 점수를 센다.
  bool _count = false;

  /// 점수를 눌러 펼친 자세한 내역.
  bool _detail = false;
  final _sparks = SparkController();

  @override
  void dispose() {
    _sparks.dispose();
    super.dispose();
  }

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
      AudioService.instance.playSfx(Sfx.starAt(i + 1));
      HapticService.instance.feed(1 + i * 3);
      // 별이 박히는 순간(0.16초 뒤)에 반짝이가 튄다. 가운데 별은 조금 위.
      _sparks.burst(
        Offset(140 + (i - 1) * 64, i == 1 ? 34 : 50),
        reach: i == 2 ? 58 : 44,
        count: 8 + i * 3,
        delay: 0.16,
      );
    }
    await Future<void>.delayed(const Duration(milliseconds: 150));
    if (mounted) setState(() => _count = true);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.score;
    Widget line(String label, int v) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(label, style: _jua.copyWith(fontSize: 15, color: Wood.textSub)),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            v > 0 ? '+${formatNumber(v)}' : formatNumber(v),
            style: _jua.copyWith(
              fontSize: 16,
              color:
                  v < 0
                      ? _minus
                      : v == 0
                      ? Wood.textSub
                      : _plus,
            ),
          ),
        ],
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 82,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              AnimatedOpacity(
                // 가운데 별이 켜질 때 함께 빛난다.
                opacity: _shown > 1 ? 1 : 0,
                duration: const Duration(milliseconds: 400),
                child: Container(
                  width: 210,
                  height: 130,
                  decoration: const BoxDecoration(
                    gradient: RadialGradient(
                      colors: [Color(0xEEFFE07A), Color(0x88FFE07A), Color(0x00FFE07A)],
                      stops: [0, 0.5, 1],
                    ),
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < 3; i++)
                    Padding(
                      padding: EdgeInsets.only(bottom: i == 1 ? 14 : 0, left: 3, right: 3),
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.center,
                        children: [
                          Image.asset(ArtAssets.starEmpty, width: i == 1 ? 66 : 52),
                          if (i < _shown)
                            // 큰 별이 위에서 날아와 쾅 박힌다.
                            TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0, end: 1),
                              duration: const Duration(milliseconds: 420),
                              builder: (_, v, child) {
                                final land = (v / 0.4).clamp(0.0, 1.0);
                                final squash = v < 0.4 ? 0.0 : sin((v - 0.4) / 0.6 * pi * 2) * (1 - v) * 0.3;
                                return Opacity(
                                  opacity: min(1, land * 2),
                                  child: Transform.rotate(
                                    angle: (1 - land) * -0.7,
                                    child: Transform.scale(scale: 2.6 - 1.6 * land * land + squash, child: child),
                                  ),
                                );
                              },
                              child: Image.asset(ArtAssets.starFull, width: i == 1 ? 66 : 52),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
              Positioned.fill(child: SparkLayer(controller: _sparks)),
            ],
          ),
        ),
        SizedBox(
          height: 92,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset(ArtAssets.sparkle, width: 26),
              const SizedBox(width: 10),
              switch (widget.buddy) {
                final f? => FriendSprite(friend: f, height: 92, waving: true),
                null => const MarmotSprite(pose: MarmotPose.victory, height: 90),
              },
              const SizedBox(width: 10),
              Image.asset(ArtAssets.sparkle, width: 20),
            ],
          ),
        ),
        if (_detail) ...[
          const SizedBox(height: 8),
          _Inset(
            child: Column(
              children: [
                line('정확히 먹인 마멋', s.fedPoints),
                if (s.calmPenalty != 0) line('진정시킨 마멋', -s.calmPenalty.abs()),
                if (s.fleePenalty != 0) line('틀린 칸', -s.fleePenalty.abs()),
                line('남은 하트', s.heartBonus),
                if (widget.parSeconds > 0)
                  line('시간 ${formatTime(widget.seconds)} / 기준 ${formatTime(widget.parSeconds)}', s.timeBonus),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        Semantics(
          button: true,
          label: '점수 자세히 보기',
          child: GestureDetector(
            onTap: () => setState(() => _detail = !_detail),
            child: Container(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 8),
              decoration: BoxDecoration(
                color: Wood.yellow,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Wood.outline, width: 2),
                boxShadow: const [BoxShadow(color: Wood.rimShade, offset: Offset(0, 3))],
              ),
              child: Row(
                children: [
                  Text('점수', style: _jua.copyWith(fontSize: 19, color: Wood.text)),
                  Icon(_detail ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 22, color: Wood.textSub),
                  const Spacer(),
                  if (widget.badge != null)
                    AnimatedScale(
                      scale: _count ? 1 : 0,
                      duration: const Duration(milliseconds: 320),
                      curve: Curves.easeOutBack,
                      child: Container(
                        margin: const EdgeInsets.only(right: 8),
                        padding: const EdgeInsets.fromLTRB(9, 3, 9, 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE0705C),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Wood.outline, width: 1.5),
                        ),
                        child: Text(
                          widget.badge!,
                          style: _jua.copyWith(fontSize: 14, height: 1.1, color: const Color(0xFFFFF8EA)),
                        ),
                      ),
                    ),
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: _count ? s.total.toDouble() : 0),
                    duration: const Duration(milliseconds: 700),
                    curve: Curves.easeOutCubic,
                    builder:
                        (_, v, __) => Text(
                          formatNumber(v.round()),
                          style: _jua.copyWith(fontSize: 26, height: 1.1, color: Wood.text),
                        ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (widget.skillNote case final note?) ...[const SizedBox(height: 10), _StarNote(text: note, show: _count)],
        if (widget.friendStep case final step?) ...[const SizedBox(height: 10), _FriendSteps(step: step, run: _count)],
        for (final m in widget.missionsDone) ...[
          const SizedBox(height: 10),
          _StarNote(text: '할 일 완료! $m', show: _count),
        ],
        if (widget.starNote case final note?) ...[const SizedBox(height: 10), _StarNote(text: note, show: _count)],
        if (widget.goal case final goal?) ...[const SizedBox(height: 10), _GoalRow(goal: goal, run: _count)],
        if (widget.streak case final streak?) ...[
          const SizedBox(height: 8),
          StreakBar(streak: streak, nextStage: widget.nextStage),
        ],
      ],
    );
  }
}

/// 새 친구까지 남은 발자국. 이 판에서 찍은 발자국이 하나씩 콩콩 찍힌다.
class _FriendSteps extends StatelessWidget {
  const _FriendSteps({required this.step, required this.run});
  final FriendStep step;
  final bool run;

  @override
  Widget build(BuildContext context) {
    final left = step.need - step.after;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 7, 12, 8),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF1CF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFB5CC7E), width: 1.5),
      ),
      child: Column(
        children: [
          Text(
            step.found != null ? '똑똑! 누가 찾아왔나 봐요' : '새 친구까지 발자국 $left개',
            style: _jua.copyWith(fontSize: 16, height: 1.2, color: Wood.text),
          ),
          const SizedBox(height: 5),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < step.need; i++)
                Padding(
                  padding: EdgeInsets.fromLTRB(3, i.isEven ? 0 : 4, 3, i.isEven ? 4 : 0),
                  child: Stack(
                    children: [
                      const Icon(Icons.pets, size: 21, color: Color(0xFFCBD8A2)),
                      if (i < step.before)
                        const Icon(Icons.pets, size: 21, color: Color(0xFF7FA848))
                      else if (i < step.after)
                        AnimatedScale(
                          scale: run ? 1 : 0,
                          duration: Duration(milliseconds: 360 + 240 * (i - step.before)),
                          curve: const Interval(0.35, 1, curve: Curves.elasticOut),
                          child: const Icon(Icons.pets, size: 21, color: Color(0xFFE8894A)),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 굴 꾸미기 별을 받았다고 알리는 한 줄. 별이 통 하고 튀어나온다.
class _StarNote extends StatelessWidget {
  const _StarNote({required this.text, required this.show});
  final String text;
  final bool show;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        AnimatedScale(
          scale: show ? 1 : 0,
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeOutBack,
          child: Image.asset(ArtAssets.starFull, width: 24, height: 24),
        ),
        const SizedBox(width: 5),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(text, style: _jua.copyWith(fontSize: 16, color: Wood.text)),
          ),
        ),
      ],
    );
  }
}

/// 다음 목표 한 줄과 차오르는 막대. [run]이 켜지면 이 판에서 나아간 만큼 찬다.
class _GoalRow extends StatelessWidget {
  const _GoalRow({required this.goal, required this.run});
  final NextGoal goal;
  final bool run;

  @override
  Widget build(BuildContext context) {
    double part(int v) => (v / goal.target).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(
              goal.reached ? Icons.celebration_rounded : Icons.flag_rounded,
              size: 20,
              color: goal.reached ? const Color(0xFFE0705C) : _plus,
            ),
            const SizedBox(width: 5),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(goal.text, style: _jua.copyWith(fontSize: 16, color: Wood.text)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        _Bar(from: part(goal.before), to: run ? part(goal.value) : part(goal.before)),
      ],
    );
  }
}

/// 크림색 홈에 초록이 차오르는 막대.
class _Bar extends StatelessWidget {
  const _Bar({required this.from, required this.to});
  final double from;
  final double to;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 13,
      decoration: BoxDecoration(
        color: Wood.creamDeep,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: Wood.innerLine, width: 1.4),
      ),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: from, end: to),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder:
            (_, v, __) => FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: v,
              child: DecoratedBox(
                decoration: BoxDecoration(color: const Color(0xFF9CC45E), borderRadius: BorderRadius.circular(6)),
              ),
            ),
      ),
    );
  }
}

const _plus = Color(0xFF6E9A38);
const _minus = Color(0xFFD0533F);

/// 팝업 안의 오목한 크림 칸.
class _Inset extends StatelessWidget {
  const _Inset({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      decoration: BoxDecoration(
        color: Wood.creamDeep,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Wood.innerLine, width: 1.5),
      ),
      child: child,
    );
  }
}

/// 실패(하트 1개로 이어 하기 · 다시 · 지도).
/// [left]는 아직 숨어 있는 마멋(덩치별 수), [total]은 판 전체 마멋 수. 절반 넘게 찾고 세 마리 이하로 남았으면
/// 숨은 마멋들이 고개를 내밀어 아쉬움을 살린다. [streak]은 지금까지 이은 연속 성공.
Future<FailChoice> showFailPopup(
  BuildContext context, {
  required bool canRevive,
  required Map<int, int> left,
  required int total,
  int streak = 0,
  String leaveLabel = '지도로',
}) async {
  final n = left.values.fold(0, (a, b) => a + b);
  final near = n <= 3 && n * 2 <= total;
  final text = [
    near ? '$n마리만 더 찾으면 됐는데!' : '아직 $n마리가 숨어 있어요.',
    if (canRevive) '하트 1개를 받고 이어서 할 수 있어요.' else '다시 해 볼까요?',
    if (canRevive && streak > 0) '이어서 깨면 연속 성공 $streak판도 지켜져요.',
  ].join('\n');
  final r = await showMarmotPopup<FailChoice>(
    context,
    title: near ? '아깝다!' : '하트를 모두 잃었어요',
    barrierDismissible: false,
    child: _juaWrap(
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [for (var i = 0; i < 3; i++) Image.asset(ArtAssets.heartEmpty, width: 34)],
          ),
          const SizedBox(height: 6),
          if (near)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final e in left.entries)
                  for (var i = 0; i < e.value; i++)
                    Flexible(
                      child: Breathing(
                        amount: 0.04,
                        child: MarmotSprite(size: MarmotSize.fromWeight(e.key), pose: MarmotPose.hiding, height: 76),
                      ),
                    ),
              ],
            )
          else
            const MarmotSprite(pose: MarmotPose.fleeing, height: 92),
          const SizedBox(height: 10),
          _Bar(from: 0, to: total == 0 ? 0 : (total - n) / total),
          const SizedBox(height: 8),
          _Inset(
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: _jua.copyWith(fontSize: 16, color: Wood.text, height: 1.35),
            ),
          ),
        ],
      ),
    ),
    actions:
        (ctx) => [
          if (canRevive)
            _juaWrap(
              PrimaryButton(
                label: '하트 받고 이어 하기',
                icon: Icons.favorite_rounded,
                height: 54,
                fontSize: 19,
                onPressed: () => Navigator.pop(ctx, FailChoice.revive),
              ),
            ),
          Row(
            children: [
              Expanded(
                child: _juaWrap(
                  // 이어 하기가 없으면 다시 하기가 주 버튼이다.
                  canRevive
                      ? SecondaryButton(label: '다시 하기', onPressed: () => Navigator.pop(ctx, FailChoice.retry))
                      : PrimaryButton(
                        label: '다시 하기',
                        height: 52,
                        fontSize: 18,
                        onPressed: () => Navigator.pop(ctx, FailChoice.retry),
                      ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _juaWrap(
                  SecondaryButton(
                    label: leaveLabel,
                    green: false,
                    onPressed: () => Navigator.pop(ctx, FailChoice.toMap),
                  ),
                ),
              ),
            ],
          ),
        ],
  );
  return r ?? FailChoice.toMap;
}

/// 새 덩치 마멋이 처음 나오는 판에서 띄우는 소개 팝업(31판 중간 마멋, 91판 큰 마멋).
Future<void> showNewMarmotPopup(BuildContext context, MarmotSize size) async {
  final text = switch (size) {
    MarmotSize.small => '작은 마멋은 무게 1이에요.\n쌀과자 1개를 줘요.',
    MarmotSize.medium =>
      '이번 판부터 중간 마멋이 나와요.\n중간 마멋은 무게 2, 쌀과자도 2개!\n'
          '숫자 2는 작은 마멋 둘일 수도,\n중간 마멋 하나일 수도 있어요.',
    MarmotSize.large =>
      '이번 판부터 큰 마멋이 나와요.\n큰 마멋은 무게 3, 쌀과자도 3개!\n'
          '숫자 3은 작은 마멋에 중간 마멋,\n또는 큰 마멋 하나일 수 있어요.',
  };
  await showMarmotPopup<void>(
    context,
    title: '새 친구 등장!',
    child: _juaWrap(
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const MarmotSprite(pose: MarmotPose.idle, size: MarmotSize.small, height: 70),
              const SizedBox(width: 10),
              MarmotSprite(pose: MarmotPose.wave, size: size, height: 104),
            ],
          ),
          const SizedBox(height: 10),
          _Inset(
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: _jua.copyWith(fontSize: 16, color: Wood.text, height: 1.35),
            ),
          ),
        ],
      ),
    ),
    actions:
        (ctx) => [
          _juaWrap(PrimaryButton(label: '알겠어요', height: 54, fontSize: 19, onPressed: () => Navigator.pop(ctx))),
        ],
  );
}

/// 육각형 판 소개(처음 나오는 스테이지에서). 가운데 숫자와 둘레 6칸을 그림으로 보여 준다.
Future<void> showHexIntroPopup(BuildContext context) => showMarmotPopup<void>(
  context,
  title: '육각형 판 등장!',
  child: _juaWrap(
    Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const _HexExample(cell: 56),
        const SizedBox(height: 10),
        _Inset(
          child: Text(
            '이제 칸이 육각형이에요.\n숫자는 맞닿은 6칸에 숨은\n마멋 무게를 모두 더한 값이에요.',
            textAlign: TextAlign.center,
            style: _jua.copyWith(fontSize: 16, color: Wood.text, height: 1.35),
          ),
        ),
      ],
    ),
  ),
  actions:
      (ctx) => [_juaWrap(PrimaryButton(label: '알겠어요', height: 54, fontSize: 19, onPressed: () => Navigator.pop(ctx)))],
);

/// 새 규칙 소개(41 냇물 · 61 짝꿍 · 81 안개 숫자). 작은 보기 판으로 보여 준다.
Future<void> showRuleIntroPopup(BuildContext context, RuleKind rule) {
  final (title, text) = switch (rule) {
    RuleKind.stream => ('냇물 등장!', '칸 사이로 냇물이 흘러요.\n물 건너편에 있는 마멋은\n숫자에 더하지 않아요.'),
    RuleKind.pairs => ('짝꿍 마멋 등장!', '마멋이 둘씩 짝꿍으로 숨었어요.\n짝꿍은 꼭 붙어 있고(대각선도),\n다른 짝과는 닿지 않아요.'),
    RuleKind.fog => ('안개 숫자 등장!', '안개가 숫자를 가렸어요.\n1~2는 1이거나 2라는 뜻이에요.\n둘레의 다른 숫자로 알아내요.'),
  };
  return showMarmotPopup<void>(
    context,
    title: title,
    child: _juaWrap(
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          RuleExample(rule: rule, cell: 56),
          const SizedBox(height: 10),
          _Inset(
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: _jua.copyWith(fontSize: 16, color: Wood.text, height: 1.35),
            ),
          ),
        ],
      ),
    ),
    actions:
        (ctx) => [
          _juaWrap(PrimaryButton(label: '알겠어요', height: 54, fontSize: 19, onPressed: () => Navigator.pop(ctx))),
        ],
  );
}

/// 새 규칙을 보여 주는 3×3 보기 판. 가운데 칸의 숫자는 실제 규칙으로 계산한다.
class RuleExample extends StatelessWidget {
  const RuleExample({super.key, required this.rule, required this.cell});
  final RuleKind rule;
  final double cell;

  static final puzzles = {
    // 왼쪽 마멋만 더해 1. 오른쪽 마멋은 물 건너편.
    RuleKind.stream: Puzzle.fromRows(['000', '101', '000'], startCol: 1, startRow: 1, stream: const [(1, 2), (4, 5)]),
    RuleKind.pairs: Puzzle.fromRows(['110', '000', '000'], startCol: 1, startRow: 1, pairs: true),
    RuleKind.fog: Puzzle.fromRows(['100', '000', '001'], startCol: 1, startRow: 1, fog: const {4: 1}),
  };

  @override
  Widget build(BuildContext context) {
    final p = puzzles[rule]!;
    final l = p.layout;
    const mid = 4;
    final low = p.fog[mid];
    final n = low ?? p.sniff(mid);
    Widget tile(String a) => Image.asset(a, width: cell, height: cell, fit: BoxFit.fill);
    Rect rectOf(int i) => Rect.fromLTWH(l.leftOf(i) * cell, l.topOf(i) * cell, cell, cell);
    final found = [
      for (var i = 0; i < l.length; i++)
        if (p.weights[i] > 0) i,
    ];
    return SizedBox(
      width: l.width * cell,
      height: l.height * cell,
      child: Stack(
        children: [
          for (var i = 0; i < l.length; i++)
            Positioned.fromRect(
              rect: rectOf(i),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (i == mid) ...[
                    tile(GameArt.sand),
                    if (low != null) tile(GameArt.fog),
                    Text(
                      low == null ? '$n' : '$n~${n + 1}',
                      style: _jua.copyWith(fontSize: cell * (low == null ? 0.6 : 0.4), height: 1, color: sniffColor(n)),
                    ),
                  ] else if (p.weights[i] > 0) ...[
                    tile(GameArt.hole),
                    Image.asset(ArtAssets.fedFrame(MarmotSize.small, 'idle0'), width: cell, height: cell),
                  ] else
                    tile(GameArt.bushAt(l.rowOf(i), l.colOf(i))),
                ],
              ),
            ),
          if (l.stream.isNotEmpty) Positioned.fill(child: StreamView(layout: l, cellSize: cell)),
          if (p.pairs)
            Positioned.fromRect(
              rect: Rect.fromCenter(
                center: Offset.lerp(rectOf(found[0]).center, rectOf(found[1]).center, 0.5)!,
                width: cell * 0.36,
                height: cell * 0.36,
              ),
              child: const PairHeart(),
            ),
        ],
      ),
    );
  }
}

/// 가운데 숫자 2, 둘레 6칸 중 두 칸에 마멋이 있는 작은 보기.
class _HexExample extends StatelessWidget {
  const _HexExample({required this.cell});
  final double cell;

  static final _layout = BoardLayout.hex(3);
  static const _marmots = {1, 5};

  @override
  Widget build(BuildContext context) {
    final l = _layout, h = cell * l.cellHeight;
    Widget tile(String a) => Image.asset(a, width: cell, height: h, fit: BoxFit.fill);
    return SizedBox(
      width: l.width * cell,
      height: l.height * cell,
      child: Stack(
        children: [
          for (var i = 0; i < l.length; i++)
            Positioned(
              left: l.leftOf(i) * cell,
              top: l.topOf(i) * cell,
              width: cell,
              height: h,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (i == l.length ~/ 2) ...[
                    tile(GameArt.hexSand),
                    Text('2', style: _jua.copyWith(fontSize: cell * 0.6, height: 1, color: const Color(0xFF7A3F1E))),
                  ] else if (_marmots.contains(i)) ...[
                    tile(GameArt.hexHole),
                    Image.asset(ArtAssets.fedFrame(MarmotSize.small, 'idle0'), width: cell, height: cell),
                  ] else
                    tile(GameArt.hexBushAt(l.rowOf(i), l.colOf(i))),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
