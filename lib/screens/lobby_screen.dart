import 'package:flutter/material.dart';

import '../app/palette.dart';
import '../app/theme.dart';
import '../app/widgets/widgets.dart';
import '../art/marmot_sprite.dart';
import '../services/save_models.dart';
import '../services/save_service.dart';
import 'game_flow.dart';
import 'settings_screen.dart';
import 'stage_map_screen.dart';

String formatSeconds(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

/// 로비: 상단 프로필·별·설정 / 귀 달린 큰 카드(기록·마멋 도감) / 하단 "출발!".
class LobbyScreen extends StatefulWidget {
  const LobbyScreen({super.key});

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen> {
  int _tab = 0;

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
        style: AppText.heading,
        decoration: const InputDecoration(counterText: ''),
      ),
      actions: (ctx) => [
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
      body: GridBackdrop(
        grassHeight: 70,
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
                      onEditName: _editName,
                      onSettings: () => Navigator.of(context).push(fadeRoute(const SettingsScreen())),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          EaredCard(
                            title: _tab == 0 ? '기록' : '마멋 도감',
                            titleIcon: _tab == 0 ? Icons.pets : Icons.menu_book_rounded,
                            child: _tab == 0 ? _RecordsTab(data: d) : _DexTab(data: d),
                          ),
                          const Positioned(
                            right: 4,
                            top: -6,
                            child: MarmotSprite(pose: MarmotPose.sleeping, height: 64),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    MarmotTabs(
                      labels: const ['기록', '마멋 도감'],
                      icons: const [Icons.history_rounded, Icons.star_rounded],
                      index: _tab,
                      onChanged: (i) => setState(() => _tab = i),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const MarmotSprite(pose: MarmotPose.wave, height: 84),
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
  const _TopBar({required this.data, required this.onEditName, required this.onSettings});
  final SaveData data;
  final VoidCallback onEditName;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: GestureDetector(
            onTap: onEditName,
            child: Container(
              height: 56,
              decoration: BoxDecoration(
                color: Palette.grass,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Palette.outline, width: 3.5),
              ),
              child: Row(
                children: [
                  Container(
                    width: 50,
                    height: 50,
                    margin: const EdgeInsets.all(1),
                    decoration: BoxDecoration(
                      color: Palette.cream,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Palette.outline, width: 2.5),
                    ),
                    clipBehavior: Clip.antiAlias,
                    alignment: Alignment.bottomCenter,
                    child: const MarmotSprite(pose: MarmotPose.wave, height: 42),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Lv. ${data.level}',
                            style: const TextStyle(color: Palette.cream, fontSize: 15, fontWeight: FontWeight.w900)),
                        Text(data.playerName,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Palette.cream, fontSize: 14, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                  const Icon(Icons.edit_rounded, color: Palette.cream, size: 18),
                  const SizedBox(width: 10),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: Palette.creamDeep,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Palette.outline, width: 3.5),
          ),
          child: Row(
            children: [
              const Icon(Icons.star_rounded, color: Palette.riceCracker, size: 26),
              const SizedBox(width: 4),
              Text('${data.totalStars}', style: AppText.heading),
            ],
          ),
        ),
        const SizedBox(width: 8),
        RoundIconButton(icon: Icons.settings_rounded, size: 46, tooltip: '설정', onPressed: onSettings),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.icon, this.label, this.value, this.color);
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Palette.outline.withValues(alpha: 0.5), width: 2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: Palette.outline),
          const SizedBox(width: 3),
          Text('$label $value', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }
}

class _RecordsTab extends StatelessWidget {
  const _RecordsTab({required this.data});
  final SaveData data;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Palette.grassLight.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Palette.grass, width: 2.5),
          ),
          child: const Row(
            children: [
              Icon(Icons.local_florist_rounded, color: Palette.clover),
              SizedBox(width: 8),
              Expanded(
                child: Text('오늘도 마멋마멋한 하루가 시작됐어요!\n— 마멋들과 함께 풀밭을 지켜 주세요!', style: AppText.body),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: data.records.isEmpty
              ? const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      MarmotSprite(pose: MarmotPose.hiding, height: 80),
                      SizedBox(height: 8),
                      Text('아직 기록이 없어요.\n"출발!"을 눌러 첫 판을 해 보세요.',
                          textAlign: TextAlign.center, style: AppText.sub),
                    ],
                  ),
                )
              : ListView.separated(
                  padding: EdgeInsets.zero,
                  itemCount: data.records.length,
                  separatorBuilder: (_, __) => const Divider(height: 1, color: Palette.gridLine, thickness: 2),
                  itemBuilder: (_, i) {
                    final r = data.records[i];
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          Icon(r.cleared ? Icons.auto_awesome_rounded : Icons.close_rounded,
                              color: r.cleared ? Palette.riceCrackerDeep : Palette.heart),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${r.title} ${r.cleared ? '클리어!' : '실패'}', style: AppText.heading),
                                const SizedBox(height: 4),
                                Wrap(
                                  spacing: 6,
                                  children: [
                                    _Pill(Icons.star_rounded, '별', '${r.stars}', Palette.riceCracker.withValues(alpha: 0.5)),
                                    _Pill(Icons.emoji_events_rounded, '점수', '${r.score}', Palette.grassLight.withValues(alpha: 0.5)),
                                    _Pill(Icons.timer_rounded, '', formatSeconds(r.seconds), Palette.creamDeep),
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
        for (final (size, name, desc) in _entries)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Palette.creamDeep,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Palette.outline, width: 2.5),
            ),
            child: Builder(builder: (context) {
              final fed = data.dex[size.weight] ?? 0;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(name, style: AppText.heading),
                      const SizedBox(width: 6),
                      Text('무게 ${size.weight} · $desc', style: AppText.sub),
                      const Spacer(),
                      Text('먹인 수 $fed', style: AppText.heading),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      for (final (pose, label, need) in _poses)
                        _PoseSlot(size: size, pose: pose, label: label, need: need, unlocked: fed >= need),
                    ],
                  ),
                ],
              );
            }),
          ),
      ],
    );
  }
}

class _PoseSlot extends StatelessWidget {
  const _PoseSlot({required this.size, required this.pose, required this.label, required this.need, required this.unlocked});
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
          child: unlocked
              ? MarmotSprite(size: size, pose: pose, height: 52)
              : const Center(child: Icon(Icons.lock_rounded, color: Palette.textSub, size: 30)),
        ),
        const SizedBox(height: 2),
        Text(unlocked ? label : '$need마리', style: AppText.sub.copyWith(fontSize: 12)),
      ],
    );
  }
}
