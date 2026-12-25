import 'dart:async';

import 'package:flutter/material.dart';

import '../app/app_constants.dart';
import '../app/format.dart';
import '../app/palette.dart';
import '../app/theme.dart';
import '../app/widgets/widgets.dart';
import '../art/marmot_sprite.dart';
import '../services/daily_progress.dart';
import '../services/save_models.dart';
import '../services/save_service.dart';
import 'burrow_screen.dart';
import 'daily_screen.dart';
import 'friend_dex.dart';
import 'game_flow.dart';
import 'mission_tab.dart';
import 'settings_screen.dart';
import 'stage_map_screen.dart';

String formatSeconds(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

/// 로비: 상단 프로필·별·설정 / 오늘의 마멋 · 마멋 굴 입구 / 귀 달린 큰 카드(기록·마멋 도감) / 하단 "출발!".
class LobbyScreen extends StatefulWidget {
  const LobbyScreen({super.key});

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen> with WidgetsBindingObserver {
  int _tab = 0;

  /// 마지막으로 그린 날. 켜 둔 채 자정을 넘겼는지 1분마다 본다.
  String _day = DailyProgress.keyOf(SaveService.now());
  Timer? _dayCheck;
  final _starKey = GlobalKey();

  static const _titles = [
    ('오늘 할 일', '할 일', Icons.checklist_rounded),
    ('기록', '기록', Icons.history_rounded),
    ('마멋 도감', '도감', Icons.menu_book_rounded),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => SaveService.instance.refreshMissions());
    // 다른 화면이 위에 떠 있는 동안에도 돌아서, 로비로 돌아오면 이미 오늘 것이다.
    _dayCheck = Timer.periodic(const Duration(minutes: 1), (_) {
      if (DailyProgress.keyOf(SaveService.now()) != _day) _refreshDay();
    });
  }

  void _refreshDay() {
    setState(() => _day = DailyProgress.keyOf(SaveService.now()));
    SaveService.instance.refreshMissions();
  }

  @override
  void dispose() {
    _dayCheck?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// 앱을 켜 둔 채 날이 바뀌었을 수 있어, 돌아오면 오늘의 마멋을 새로 그린다.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) _refreshDay();
  }

  Future<void> _editName() async {
    final save = SaveService.instance;
    final controller = TextEditingController(text: save.data.playerName);
    final ok = await showMarmotPopup<bool>(
      context,
      title: '이름 바꾸기',
      child: TextField(
        controller: controller,
        maxLength: 8,
        autofocus: true,
        textAlign: TextAlign.center,
        style: const TextStyle(fontFamily: 'Jua', fontSize: 22, color: Wood.text),
        cursorColor: Wood.text,
        decoration: InputDecoration(
          counterText: '',
          hintText: '마멋 이름',
          hintStyle: const TextStyle(color: Wood.textSub),
          filled: true,
          fillColor: Wood.creamDeep,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Wood.innerLine, width: 1.5),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Wood.outline, width: 2),
          ),
        ),
      ),
      actions:
          (ctx) => [
            PrimaryButton(label: '저장', height: 52, fontSize: 20, onPressed: () => Navigator.pop(ctx, true)),
            SecondaryButton(label: '취소', green: false, onPressed: () => Navigator.pop(ctx, false)),
          ],
    );
    if (ok == true) await save.setPlayerName(controller.text);
    controller.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: MeadowBackdrop(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: SaveService.instance,
            builder: (context, _) {
              final d = SaveService.instance.data;
              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                child: Column(
                  children: [
                    _TopBar(
                      data: d,
                      starKey: _starKey,
                      onEditName: _editName,
                      onSettings: () => Navigator.of(context).push(fadeRoute(const SettingsScreen())),
                    ),
                    const SizedBox(height: 10),
                    // 낮은 화면에서는 두 입구를 나란히 놓아 카드 자리를 남긴다.
                    if (MediaQuery.sizeOf(context).height < 700)
                      Row(
                        children: [
                          Expanded(child: DailyBanner(data: d, compact: true)),
                          const SizedBox(width: 8),
                          Expanded(child: BurrowBanner(data: d, compact: true)),
                        ],
                      )
                    else ...[
                      DailyBanner(data: d),
                      const SizedBox(height: 10),
                      BurrowBanner(data: d),
                    ],
                    const SizedBox(height: 6),
                    Expanded(
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Positioned.fill(
                            child: EaredCard(
                              title: _titles[_tab].$1,
                              titleIcon: _titles[_tab].$3,
                              child: switch (_tab) {
                                0 => MissionTab(data: d, starKey: _starKey, header: _Greeting(data: d)),
                                1 => _RecordsTab(data: d),
                                _ => _DexTab(data: d),
                              },
                            ),
                          ),
                          const Positioned(
                            right: 4,
                            top: -6,
                            child: Breathing(amount: 0.03, child: MarmotSprite(pose: MarmotPose.sleeping, height: 64)),
                          ),
                          Positioned(
                            left: -6,
                            bottom: -14,
                            child: IgnorePointer(child: Image.asset(Wood.decoMushrooms, height: 30)),
                          ),
                          Positioned(
                            right: -8,
                            bottom: -12,
                            child: IgnorePointer(child: Image.asset(Wood.decoClover, height: 28)),
                          ),
                        ],
                      ),
                    ),
                    // 카드 모서리의 버섯·클로버가 아래로 14 내려와서, 그보다 넓게 띄운다.
                    const SizedBox(height: 16),
                    MarmotTabs(
                      labels: [for (final t in _titles) t.$2],
                      icons: [for (final t in _titles) t.$3],
                      badges: {0: d.missions.readyCount},
                      index: _tab,
                      onChanged: (i) => setState(() => _tab = i),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        // 고른 친구가 있으면 그 친구가 배웅한다.
                        SizedBox(
                          width: 108,
                          height: 90,
                          child: switch (d.friends.buddy) {
                            final f? => FittedBox(child: FriendSprite(friend: f, height: 90)),
                            null => const HelloMarmot(height: 90),
                          },
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: PrimaryButton(
                            label: '출발!',
                            icon: Icons.pets,
                            height: 76,
                            fontSize: 34,
                            onPressed: () => Navigator.of(context).push(fadeRoute(const StageMapScreen())),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.data, required this.starKey, required this.onEditName, required this.onSettings});
  final SaveData data;
  final GlobalKey starKey;
  final VoidCallback onEditName;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: GestureDetector(
            onTap: onEditName,
            child: WoodPill(
              padding: const EdgeInsets.fromLTRB(8, 6, 14, 7),
              child: Row(
                children: [
                  Image.asset(Wood.iconMarmotHead, width: 32, height: 29),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 이름이 한 줄을 다 쓴다. 글꼴에 말줄임표가 없어, 그래도 좁으면 줄여서 다 보여 준다.
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            data.playerName,
                            style: const TextStyle(color: Wood.text, fontSize: 14, height: 1.1),
                          ),
                        ),
                        const SizedBox(height: 1),
                        Row(
                          children: [
                            Text(
                              'Lv.${data.level}',
                              style: const TextStyle(color: Color(0xFF6E9A38), fontSize: 12, height: 1.1),
                            ),
                            const SizedBox(width: 5),
                            Expanded(child: _LevelBar(progress: data.levelProgress)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  // 아주 좁은 화면에서는 연필 자리까지 이름에 준다(눌러서 바꾸는 것은 같다).
                  if (MediaQuery.sizeOf(context).width >= 340) ...[
                    const SizedBox(width: 6),
                    const Icon(Icons.edit_rounded, color: Wood.textSub, size: 17),
                  ],
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        WoodPill(
          key: starKey,
          padding: const EdgeInsets.fromLTRB(9, 4, 14, 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset(Wood.starFull, width: 26, height: 26, semanticLabel: '굴에서 쓸 수 있는 별'),
              const SizedBox(width: 4),
              // 굴에서 쓸 수 있는 별. 받으면 차르륵 올라간다.
              TweenAnimationBuilder<double>(
                tween: Tween(end: data.spendableStars.toDouble()),
                duration: const Duration(milliseconds: 1100),
                curve: const Interval(0.6, 1),
                builder:
                    (_, v, __) => PillText(
                      Text(
                        formatNumber(v.round()),
                        style: const TextStyle(color: Wood.text, fontSize: 19, height: 1.1),
                      ),
                    ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        RoundIconButton(icon: Icons.settings_rounded, size: 44, tooltip: '설정', onPressed: onSettings),
      ],
    );
  }
}

/// 다음 레벨까지의 막대.
class _LevelBar extends StatelessWidget {
  const _LevelBar({required this.progress});
  final double progress;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 7,
      decoration: BoxDecoration(
        color: Wood.creamDeep,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: Wood.innerLine),
      ),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: progress.clamp(0.0, 1.0)),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder:
            (_, v, __) => FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: v,
              child: DecoratedBox(
                decoration: BoxDecoration(color: const Color(0xFF9CC45E), borderRadius: BorderRadius.circular(4)),
              ),
            ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.icon, this.value, this.color);
  final IconData icon;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Wood.innerLine, width: 1.4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: Palette.outline),
          const SizedBox(width: 3),
          Text(value, style: const TextStyle(fontSize: 15, color: Wood.text)),
        ],
      ),
    );
  }
}

/// 때에 맞는 인사와 다음에 할 스테이지.
class _Greeting extends StatelessWidget {
  const _Greeting({required this.data});
  final SaveData data;

  String _greeting() => switch (DateTime.now().hour) {
    >= 5 && < 11 => '좋은 아침이에요! 마멋도 막 깼어요.',
    >= 11 && < 17 => '오늘도 마멋마멋한 하루예요!',
    >= 17 && < 22 => '좋은 저녁이에요! 간식 시간이에요.',
    _ => '늦은 밤이네요. 마멋은 졸려요...',
  };

  String _next() {
    if (data.highestCleared >= AppConstants.stageCount) return '징검다리를 모두 건넜어요!';
    final n = data.currentStage;
    // 숫자를 읽은 끝소리에 맞춘 말끝(칠이에요 · 이예요).
    return '다음은 스테이지 $n${const {2, 4, 5, 9}.contains(n % 10) ? '예요' : '이에요'}.';
  }

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFFEAF1CF),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFFB5CC7E), width: 2),
    ),
    child: Row(
      children: [
        const Icon(Icons.local_florist_rounded, color: Palette.clover),
        const SizedBox(width: 8),
        Expanded(child: Text('${_greeting()}\n${_next()}', style: AppText.body.copyWith(height: 1.35))),
      ],
    ),
  );
}

class _RecordsTab extends StatelessWidget {
  const _RecordsTab({required this.data});
  final SaveData data;

  static String _ago(DateTime at) {
    final d = DateTime.now().difference(at);
    if (d.inMinutes < 1) return '방금';
    if (d.inHours < 1) return '${d.inMinutes}분 전';
    if (d.inDays < 1) return '${d.inHours}시간 전';
    return '${d.inDays}일 전';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child:
              data.records.isEmpty
                  ? const FittedBox(
                    fit: BoxFit.scaleDown, // 낮은 화면에서는 조금 줄인다
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        MarmotSprite(pose: MarmotPose.hiding, height: 80),
                        SizedBox(height: 8),
                        Text('아직 기록이 없어요.\n"출발!"을 눌러 첫 판을 해 보세요.', textAlign: TextAlign.center, style: AppText.sub),
                      ],
                    ),
                  )
                  : ListView.separated(
                    padding: EdgeInsets.zero,
                    itemCount: data.records.length,
                    separatorBuilder: (_, __) => const Divider(height: 1, color: Wood.creamDeep, thickness: 2),
                    itemBuilder: (_, i) {
                      final r = data.records[i];
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 50,
                              height: 56,
                              child: FittedBox(
                                child: MarmotSprite(
                                  size: MarmotSize.small,
                                  pose: r.cleared ? MarmotPose.victory : MarmotPose.fleeing,
                                  height: 60,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${r.title} ${r.cleared ? '클리어!' : '실패'}',
                                          overflow: TextOverflow.fade,
                                          softWrap: false,
                                          style: AppText.heading,
                                        ),
                                      ),
                                      Text(_ago(r.at), style: AppText.sub.copyWith(fontSize: 13)),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    children: [
                                      if (r.cleared) StarRow(filled: r.stars, size: 21),
                                      _Pill(
                                        Icons.emoji_events_rounded,
                                        formatNumber(r.score),
                                        Palette.grassLight.withValues(alpha: 0.5),
                                      ),
                                      _Pill(Icons.timer_rounded, formatSeconds(r.seconds), Palette.creamDeep),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
        ),
      ],
    );
  }
}

class _DexTab extends StatelessWidget {
  const _DexTab({required this.data});
  final SaveData data;

  static const _entries = [
    (MarmotSize.small, '작은 마멋', '동글동글 새끼'),
    (MarmotSize.medium, '중간 마멋', '기본 덩치'),
    (MarmotSize.large, '큰 마멋', '볼 빵빵 먹보'),
  ];

  // (포즈, 이름, 필요한 먹인 수)
  static const _poses = [
    (MarmotPose.idle, '기본', 0),
    (MarmotPose.eating, '먹는 중', 1),
    (MarmotPose.victory, '만세', 10),
    (MarmotPose.sleeping, '쿨쿨', 30),
  ];

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        FriendDex(book: data.friends),
        for (final (size, name, desc) in _entries)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Wood.creamDeep,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Wood.innerLine, width: 1.6),
            ),
            child: Builder(
              builder: (context) {
                final fed = data.dex[size.weight] ?? 0;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(name, style: AppText.heading),
                        const Spacer(),
                        Text('먹인 수 ${formatNumber(fed)}', style: AppText.body),
                      ],
                    ),
                    Text('무게 ${size.weight}, $desc', style: AppText.sub.copyWith(fontSize: 14)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        for (final (pose, label, need) in _poses)
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: _PoseSlot(size: size, pose: pose, label: label, need: need, unlocked: fed >= need),
                            ),
                          ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
      ],
    );
  }
}

class _PoseSlot extends StatelessWidget {
  const _PoseSlot({
    required this.size,
    required this.pose,
    required this.label,
    required this.need,
    required this.unlocked,
  });
  final MarmotSize size;
  final MarmotPose pose;
  final String label;
  final int need;
  final bool unlocked;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: 56,
          child:
              unlocked
                  ? MarmotSprite(size: size, pose: pose, height: 52)
                  // 아직 못 본 모습은 그림자로만 보여 준다.
                  : Stack(
                    alignment: Alignment.bottomCenter,
                    children: [
                      ColorFiltered(
                        colorFilter: const ColorFilter.mode(Color(0x59805C3C), BlendMode.srcIn),
                        child: MarmotSprite(size: size, pose: pose, height: 52),
                      ),
                      Positioned(bottom: 2, child: Image.asset(Wood.lock, height: 22)),
                    ],
                  ),
        ),
        const SizedBox(height: 2),
        Text(unlocked ? label : '$need마리', style: AppText.sub.copyWith(fontSize: 14.5)),
      ],
    );
  }
}
