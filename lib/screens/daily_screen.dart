import 'package:flutter/material.dart';

import '../app/app_constants.dart';
import '../app/theme.dart';
import '../app/widgets/widgets.dart';
import '../art/marmot_sprite.dart';
import '../game/engine/engine.dart' show StageSpec, dailySpecOf;
import '../game/game_contract.dart';
import '../game/ui/game_screen.dart';
import '../services/board_save.dart';
import '../services/burrow.dart';
import '../services/daily_progress.dart';
import '../services/save_models.dart';
import '../services/save_service.dart';
import 'burrow_screen.dart';
import 'game_flow.dart';

/// 지금 시각. 테스트에서 날짜를 정할 때만 바꾼다.
@visibleForTesting
DateTime Function() dailyNow = DateTime.now;

const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];
const _stampGreen = Color(0xFF7FA040);

/// 로비 위쪽의 오늘의 마멋 입구. 아직 열리지 않았으면 여는 조건을 알려 준다.
class DailyBanner extends StatelessWidget {
  const DailyBanner({super.key, required this.data, this.compact = false});
  final SaveData data;

  /// 낮은 화면에서 마멋 굴과 나란히 놓을 때.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final today = dailyNow();
    final open = data.dailyUnlocked;
    final done = data.daily.isDone(today);
    final streak = data.daily.streakOn(today);
    // 오늘 한 판으로 받을 수 있는 별 전부(판의 별 3개 + 추가 별 + 도장 선물).
    final most = 3 + SkillStars.most + data.daily.giftIfCleared(today).total;
    // 두 입구를 나란히 놓는 낮은 화면에서는 읽히는 크기로 짧게 말한다.
    final short =
        !open
            ? '${AppConstants.dailyUnlockStage}판 깨면 열려요'
            : done
            ? '오늘 도장 완료!'
            : '별 최대 $most개!';
    final sub =
        compact
            ? short
            : !open
            ? '스테이지 ${AppConstants.dailyUnlockStage}을 깨면 열려요'
            : done
            ? '오늘 도장을 받았어요!'
            : streak > 0
            ? '오늘도 하면 ${streak + 1}일째, 별 최대 $most개!'
            : '한 판만 해도 별 최대 $most개!';
    return Semantics(
      button: open,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: open ? () => Navigator.of(context).push(fadeRoute(const DailyScreen())) : null,
        child: WoodBox(
          radius: 20,
          rimWidth: 4,
          depth: 3,
          height: 58,
          fill: !open ? Wood.creamDeep : (done ? const Color(0xFFEAF1CF) : const Color(0xFFFBE3A4)),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: [
              // 바로 아래 마멋 굴 입구와 글자 시작 자리를 맞춘다.
              SizedBox(
                width: 38,
                child:
                    open
                        ? Icon(
                          done ? Icons.pets : Icons.calendar_month_rounded,
                          size: 30,
                          color: done ? _stampGreen : Wood.text,
                        )
                        : Image.asset(Wood.lock, height: 26),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('오늘의 마멋', style: TextStyle(color: Wood.text, fontSize: 18, height: 1.15)),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(sub, style: const TextStyle(color: Wood.textSub, fontSize: 14, height: 1.2)),
                    ),
                  ],
                ),
              ),
              if (open && done && !compact) StarRow(filled: data.daily.starsOn(today), size: 20),
              if (open && !done && !compact) Image.asset(Wood.starFull, width: 28, height: 28),
              if (open && !done && !compact) const Icon(Icons.chevron_right_rounded, color: Wood.text, size: 28),
            ],
          ),
        ),
      ),
    );
  }
}

/// 오늘의 마멋: 날마다 하나씩 나오는 판, 연속 기록, 이번 달 도장판.
class DailyScreen extends StatefulWidget {
  const DailyScreen({super.key});

  @override
  State<DailyScreen> createState() => _DailyScreenState();
}

class _DailyScreenState extends State<DailyScreen> with WidgetsBindingObserver {
  /// 방금 찍은 도장(쾅 찍히는 연출을 한 번 한다).
  String? _justStamped;

  /// 그 도장으로 받은 굴 꾸미기 별.
  int _justGift = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) setState(() {});
  }

  Future<void> _play() async {
    // 자정을 넘겨도 시작한 날의 판으로 친다.
    final launch = DailyLaunch(dailyNow());
    final nav = Navigator.of(context);
    while (mounted) {
      final o = await nav.push<GameOutcome>(fadeRoute(GameScreen(launch: launch)));
      if (o == null) break;
      await SaveService.instance.applyOutcome(o);
      if (o.nextAction != NextAction.retry) break;
    }
    if (!mounted) return;
    final c = SaveService.instance.takeDailyClear();
    setState(() {
      _justStamped = c == null ? null : DailyProgress.keyOf(launch.date);
      _justGift = c?.gift.total ?? 0;
    });
    if (c == null) return;
    // 도장이 찍히는 것을 먼저 보여 준다.
    await Future<void>.delayed(const Duration(milliseconds: 1300));
    if (mounted) await _celebrate(c);
  }

  Future<void> _celebrate(DailyClear c) => showMarmotPopup<void>(
    context,
    title: '${c.streak}일째 만나요!',
    overlay: c.milestone || c.gift.total > c.gift.stamp ? const Confetti() : null,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        MarmotSprite(pose: MarmotPose.victory, height: 100),
        const SizedBox(height: 10),
        _GiftCount(c.gift.total),
        const SizedBox(height: 4),
        for (final (label, n) in [
          ('오늘 도장 선물', c.gift.stamp),
          ('${c.streak}일 연속 선물', c.gift.week),
          ('이번 달 도장 ${c.gift.monthCount}개 선물', c.gift.month),
        ])
          if (n > 0) Text('$label: 별 $n개', style: AppText.sub.copyWith(fontSize: 16)),
        const SizedBox(height: 8),
        Text(
          [
            _stampLine(SaveService.instance.data),
            if (c.napsUsed > 0) '낮잠권 ${c.napsUsed}장이 빠진 날을 지켜 줬어요.',
            if (c.milestone) '${c.streak}일을 이어서 만났어요. 대단해요!',
            if (c.gotNap) '낮잠권을 한 장 받았어요.\n하루 쉬어도 기록이 이어져요.',
          ].join('\n'),
          style: const TextStyle(fontFamily: 'Jua'),
        ),
      ],
    ),
    actions: (ctx) => [PrimaryButton(label: '좋아요', height: 52, fontSize: 20, onPressed: () => Navigator.pop(ctx))],
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: MeadowBackdrop(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: ListenableBuilder(
              listenable: SaveService.instance,
              builder: (context, _) {
                final p = SaveService.instance.data.daily;
                final today = dailyNow();
                final done = p.isDone(today);
                final playing = BoardSave.instance.find(DailyLaunch(today)) != null;
                return Column(
                  children: [
                    SizedBox(
                      height: 52,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          const WoodRibbon(title: '오늘의 마멋', fontSize: 21, minWidth: 200),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: RoundIconButton(
                              icon: Icons.arrow_back_rounded,
                              size: 44,
                              tooltip: '뒤로',
                              onPressed: () => Navigator.of(context).pop(),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: EaredCard(
                          child: ListView(
                            shrinkWrap: true,
                            padding: EdgeInsets.zero,
                            children: [
                              _StreakRow(progress: p, today: today),
                              const SizedBox(height: 8),
                              _TodayGift(progress: p, today: today),
                              const SizedBox(height: 8),
                              _StampGoal(data: SaveService.instance.data),
                              const SizedBox(height: 8),
                              _Calendar(progress: p, today: today, justStamped: _justStamped, justGift: _justGift),
                              const SizedBox(height: 8),
                              _TodayBoard(spec: dailySpecOf(today), today: today, stars: p.starsOn(today)),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        MarmotSprite(pose: done ? MarmotPose.victory : MarmotPose.wave, height: 84),
                        const SizedBox(width: 8),
                        Expanded(
                          child: PrimaryButton(
                            label:
                                playing
                                    ? '이어서 하기'
                                    : done
                                    ? '한 번 더'
                                    : '시작!',
                            icon: Icons.pets,
                            height: 68,
                            fontSize: 28,
                            onPressed: _play,
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// 받은 별을 크게 보여 준다. 통 하고 튀어나온다.
class _GiftCount extends StatelessWidget {
  const _GiftCount(this.count);
  final int count;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0.3, end: 1),
    duration: const Duration(milliseconds: 520),
    curve: Curves.elasticOut,
    builder: (_, v, child) => Transform.scale(scale: v, child: child),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(Wood.starFull, width: 40, height: 40),
          const SizedBox(width: 6),
          Text('굴 꾸미기 별 $count개', style: const TextStyle(fontFamily: 'Jua', color: Wood.text, fontSize: 24)),
        ],
      ),
    ),
  );
}

/// 연속 기록과 낮잠권.
class _StreakRow extends StatelessWidget {
  const _StreakRow({required this.progress, required this.today});
  final DailyProgress progress;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final streak = progress.streakOn(today);
    final need = progress.isDone(today) ? 0 : progress.napsNeeded(today);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(Icons.local_fire_department_rounded, color: Color(0xFFE8894A), size: 36),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    streak > 0 ? '$streak일 연속' : '오늘부터 시작해요',
                    style: const TextStyle(color: Wood.text, fontSize: 22, height: 1.15),
                  ),
                  Text('가장 길게 ${progress.bestStreak}일', style: AppText.sub),
                ],
              ),
            ),
            Column(
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < DailyProgress.maxNaps; i++)
                      Icon(
                        Icons.bedtime_rounded,
                        size: 24,
                        color: i < progress.naps ? const Color(0xFF7C8FC4) : const Color(0xFFDCCDB2),
                      ),
                  ],
                ),
                Text('낮잠권 ${progress.naps}장', style: AppText.sub),
              ],
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          need > 0 ? '오늘 하면 낮잠권 $need장이 빠진 날을 지켜 줘요.' : '하루 빠져도 낮잠권이 기록을 지켜 줘요.',
          style: AppText.sub,
        ),
        Text(
          '${progress.daysToBonus(today)}일 더 이으면 별 ${DailyProgress.weekStars}개를 더 받아요.',
          style: AppText.sub,
        ),
      ],
    );
  }
}

/// 오늘 한 판으로 받을 별. 도장을 받은 뒤에는 내일 받을 별을 알려 준다.
class _TodayGift extends StatelessWidget {
  const _TodayGift({required this.progress, required this.today});
  final DailyProgress progress;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final done = progress.isDone(today);
    final day = done ? DateTime(today.year, today.month, today.day + 1) : today;
    final g = progress.giftIfCleared(day);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: done ? const Color(0xFFEAF1CF) : const Color(0xFFFBE3A4),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Wood.innerLine, width: 1.4),
      ),
      child: Row(
        children: [
          Image.asset(Wood.starFull, width: 34, height: 34),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${done ? '내일도' : '오늘'} 한 판이면 별 최대 ${3 + SkillStars.most + g.total}개',
                    style: const TextStyle(color: Wood.text, fontSize: 18, height: 1.2),
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    [
                      '판 1~3',
                      '추가 0~${SkillStars.most}',
                      '도장 ${g.stamp}',
                      if (g.week > 0) '연속 ${g.week}',
                      if (g.month > 0) '이번 달 ${g.month}',
                    ].join(' + '),
                    style: AppText.sub,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 모은 도장으로 다음에 살 전용 가구를 알리는 한 줄.
String _stampLine(SaveData d) {
  final item = d.nextStampItem;
  if (item == null) return '도장 ${d.spendableStamps}개를 모았어요.';
  final left = d.shortFor(item);
  return left > 0 ? '도장 $left개 더 모으면\n"${item.name}"!' : '도장으로 "${item.name}"\n놓을 수 있어요!';
}

/// 도장으로만 사는 다음 가구와 모은 도장. 누르면 마멋 굴로 간다.
class _StampGoal extends StatelessWidget {
  const _StampGoal({required this.data});
  final SaveData data;

  @override
  Widget build(BuildContext context) {
    final item = data.nextStampItem;
    final have = data.spendableStamps;
    final all = stampItems.every(data.burrow.has);
    final shown = item ?? stampItems.firstWhere((i) => !data.burrow.has(i), orElse: () => stampItems.last);
    final left = item == null ? 0 : data.shortFor(item);
    final (title, sub) = switch (item) {
      null when all => ('도장 가구를 다 모았어요!', '모은 도장 $have개'),
      null => ('부엌을 열면 새 도장 가구', '모은 도장 $have개'),
      _ when left > 0 => (item.name, '도장 $have/${item.stamps} - $left개 더 모아요'),
      _ when data.burrowUnlocked => (item.name, '도장 ${item.stamps}개로 지금 놓을 수 있어요!'),
      _ => (item.name, '스테이지 ${AppConstants.burrowUnlockStage}를 깨면 놓을 수 있어요'),
    };
    return Semantics(
      button: data.burrowUnlocked,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: data.burrowUnlocked ? () => Navigator.of(context).push(fadeRoute(const BurrowScreen())) : null,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF4CF),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFD9A63C), width: 2),
          ),
          child: Row(
            children: [
              Image.asset(shown.card, width: 52, height: 52, fit: BoxFit.contain),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(title, style: const TextStyle(color: Wood.text, fontSize: 17, height: 1.2)),
                    ),
                    FittedBox(fit: BoxFit.scaleDown, child: Text(sub, style: AppText.sub)),
                    if (item != null) ...[
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(5),
                        child: LinearProgressIndicator(
                          value: (have / item.stamps).clamp(0.0, 1.0),
                          minHeight: 8,
                          color: const Color(0xFFE0AE3E),
                          backgroundColor: Wood.creamDeep,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (data.burrowUnlocked) const Icon(Icons.chevron_right_rounded, color: Wood.text, size: 26),
            ],
          ),
        ),
      ),
    );
  }
}

/// 이번 달 도장 선물: 도장 수만큼 차오르는 막대와 선물이 놓인 자리.
class _MonthGifts extends StatelessWidget {
  const _MonthGifts({required this.progress, required this.today});
  final DailyProgress progress;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final count = progress.stampsInMonth(today);
    final next = progress.nextMonthGift(today);
    final last = DailyProgress.monthGifts.keys.last;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: (count / last).clamp(0.0, 1.0),
              minHeight: 10,
              color: _stampGreen,
              backgroundColor: Wood.cream,
            ),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              next == null
                  ? '도장 $count개! 이번 달 선물을 다 받았어요'
                  : count + 1 >= next.$1
                  ? '다음 도장을 찍으면 별 ${next.$2}개를 더 받아요'
                  : '도장 $count개 - ${next.$1}개를 모으면 별 ${next.$2}개',
              style: AppText.sub,
            ),
          ),
        ],
      ),
    );
  }
}

/// 이번 달 도장판(일요일부터). 깬 날은 발자국, 낮잠권을 쓴 날은 달.
class _Calendar extends StatelessWidget {
  const _Calendar({required this.progress, required this.today, required this.justStamped, required this.justGift});
  final DailyProgress progress;
  final DateTime today;
  final String? justStamped;
  final int justGift;

  @override
  Widget build(BuildContext context) {
    final lead = DateTime(today.year, today.month).weekday % 7;
    final days = DateTime(today.year, today.month + 1, 0).day;
    final rows = ((lead + days) / 7).ceil();
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
      decoration: BoxDecoration(
        color: Wood.creamDeep,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Wood.innerLine, width: 1.4),
      ),
      child: Column(
        children: [
          Text('${today.month}월 도장판', style: const TextStyle(color: Wood.text, fontSize: 17)),
          const SizedBox(height: 4),
          _MonthGifts(progress: progress, today: today),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final w in const ['일', '월', '화', '수', '목', '금', '토'])
                Expanded(child: Text(w, textAlign: TextAlign.center, style: AppText.sub.copyWith(fontSize: 13))),
            ],
          ),
          for (var r = 0; r < rows; r++)
            Row(
              children: [
                for (var c = 0; c < 7; c++)
                  Expanded(
                    child: SizedBox(
                      height: 36,
                      child: switch (r * 7 + c - lead + 1) {
                        final d when d < 1 || d > days => null,
                        final d => _day(DateTime(today.year, today.month, d)),
                      },
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _day(DateTime d) {
    final isToday = d.day == today.day;
    final Widget mark;
    if (progress.isDone(d)) {
      const stamp = CircleAvatar(
        radius: 16,
        backgroundColor: _stampGreen,
        child: Icon(Icons.pets, size: 19, color: Wood.cream),
      );
      mark =
          DailyProgress.keyOf(d) == justStamped
              // 위에서 내려와 쾅 찍힌다.
              ? TweenAnimationBuilder<double>(
                key: ValueKey('stamp-$justStamped'),
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 620),
                curve: Curves.bounceOut,
                builder:
                    (_, v, child) =>
                        Opacity(opacity: (v * 2).clamp(0.0, 1.0), child: Transform.scale(scale: 2.6 - 1.6 * v, child: child)),
                child: stamp,
              )
              : stamp;
    } else if (progress.isNap(d)) {
      mark = const CircleAvatar(
        radius: 16,
        backgroundColor: Color(0xFFD5DCF0),
        child: Icon(Icons.bedtime_rounded, size: 19, color: Color(0xFF6A7DB4)),
      );
    } else {
      mark = Text(
        '${d.day}',
        style: TextStyle(fontSize: 16, color: isToday || d.day < today.day ? Wood.text : Wood.textSub),
      );
    }
    return Center(
      child: Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration:
            isToday
                ? BoxDecoration(
                  shape: BoxShape.circle,
                  color: Wood.cream,
                  border: Border.all(color: const Color(0xFFE8894A), width: 2),
                )
                : null,
        child:
            DailyProgress.keyOf(d) == justStamped && justGift > 0
                ? Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [mark, _RisingStars(justGift)])
                : mark,
      ),
    );
  }
}

/// 찍힌 도장 위로 떠오르는 "별 +n".
class _RisingStars extends StatelessWidget {
  const _RisingStars(this.count);
  final int count;

  @override
  Widget build(BuildContext context) => Positioned(
    top: -14,
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1800),
      builder: (_, v, child) {
        // 도장이 찍힌 뒤(0.25)에 떠올라 끝에서 옅어진다.
        final t = ((v - 0.25) / 0.75).clamp(0.0, 1.0);
        final opacity = t < 0.7 ? (t * 8).clamp(0.0, 1.0) : (1 - t) / 0.3;
        return Transform.translate(offset: Offset(0, -26 * Curves.easeOut.transform(t)), child: Opacity(opacity: opacity, child: child));
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: Wood.cream,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Wood.innerLine, width: 1.4),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(Wood.starFull, width: 18, height: 18),
            Text(' +$count', style: const TextStyle(color: Wood.text, fontSize: 16, height: 1.1)),
          ],
        ),
      ),
    ),
  );
}

/// 오늘 판 소개: 요일 이름, 판 모양, 숨어 있는 마멋.
class _TodayBoard extends StatelessWidget {
  const _TodayBoard({required this.spec, required this.today, required this.stars});
  final StageSpec spec;
  final DateTime today;
  final int stars;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${_weekdays[today.weekday - 1]}요일 - ${spec.label}',
                style: const TextStyle(color: Wood.text, fontSize: 18),
              ),
            ),
            if (stars > 0) StarRow(filled: stars, size: 22),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: Text(spec.isHex ? '육각형 판' : '네모 판 ${spec.cols}x${spec.rows}', style: AppText.sub),
            ),
            for (final (size, n) in [
              (MarmotSize.small, spec.small),
              (MarmotSize.medium, spec.medium),
              (MarmotSize.large, spec.large),
            ])
              if (n > 0) ...[
                const SizedBox(width: 8),
                MarmotSprite(size: size, pose: MarmotPose.idle, height: 34),
                Text(' $n', style: const TextStyle(color: Wood.text, fontSize: 16)),
              ],
          ],
        ),
      ],
    );
  }
}
