import 'package:flutter/material.dart';

import '../app/app_constants.dart';
import '../app/palette.dart';
import '../app/theme.dart';
import '../app/widgets/widgets.dart';
import '../art/marmot_sprite.dart';
import '../services/audio_service.dart';
import '../services/save_models.dart';
import '../services/save_service.dart';
import 'game_flow.dart';
import 'title_screen.dart';

/// 설정. 게임 중 일시정지 메뉴에서도 `Navigator.push`로 열 수 있다.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, this.inGame = false});

  /// 판을 하는 중에 연 설정이면 판을 버리게 되는 버튼(튜토리얼·초기화)을 숨긴다.
  final bool inGame;

  Future<void> _set(GameSettings s) async {
    await SaveService.instance.updateSettings(s);
    await AudioService.instance.applySettings();
  }

  Future<void> _reset(BuildContext context) async {
    final ok = await showConfirmPopup(
      context,
      title: '데이터 초기화',
      message: '진행, 별, 도장, 가구, 기록,\n도감, 설정이 모두 지워져요.\n정말 처음부터 시작할까요?',
      okLabel: '초기화',
      danger: true,
    );
    if (!ok || !context.mounted) return;
    await SaveService.instance.reset();
    await AudioService.instance.stopBgm();
    if (!context.mounted) return;
    Navigator.of(context).pushAndRemoveUntil(fadeRoute(const TitleScreen()), (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: MeadowBackdrop(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
            child: Column(
              children: [
                SizedBox(
                  height: 52,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      const WoodRibbon(title: '설정', fontSize: 21, minWidth: 176),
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
                const SizedBox(height: 12),
                Expanded(
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: EaredCard(
                      child: ListenableBuilder(
                        listenable: SaveService.instance,
                        builder: (context, _) {
                          final s = SaveService.instance.settings;
                          return ListView(
                            shrinkWrap: true,
                            padding: EdgeInsets.zero,
                            children: [
                              _SwitchRow('배경음', Icons.music_note_rounded, s.bgm, (v) => _set(s.copyWith(bgm: v))),
                              _SwitchRow('효과음', Icons.volume_up_rounded, s.sfx, (v) => _set(s.copyWith(sfx: v))),
                              _SwitchRow('진동', Icons.vibration_rounded, s.haptic, (v) => _set(s.copyWith(haptic: v))),
                              _SwitchRow(
                                '다 채운 숫자 흐리게',
                                Icons.visibility_rounded,
                                s.dimRemaining,
                                (v) => _set(s.copyWith(dimRemaining: v)),
                                sub: '둘레 마멋을 다 찾은 숫자를 흐리게 보여요',
                              ),
                              if (!inGame) ...[
                                const SizedBox(height: 14),
                                SecondaryButton(
                                  label: '튜토리얼 다시 보기',
                                  icon: Icons.school_rounded,
                                  onPressed: () => GameFlow.playTutorial(context),
                                ),
                                const SizedBox(height: 10),
                                SecondaryButton(
                                  label: '데이터 초기화',
                                  icon: Icons.delete_outline_rounded,
                                  green: false,
                                  onPressed: () => _reset(context),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  '${AppConstants.appName} 버전 ${AppConstants.version}',
                                  textAlign: TextAlign.center,
                                  style: AppText.sub.copyWith(fontSize: 13),
                                ),
                              ],
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
                // 긴 화면에서는 아래 빈 풀밭에서 마멋이 낮잠을 잔다.
                if (MediaQuery.sizeOf(context).height >= 740) const _NapSpot(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NapSpot extends StatelessWidget {
  const _NapSpot();

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 150,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Image.asset(Wood.decoMushrooms, height: 44),
        const SizedBox(width: 10),
        const Breathing(amount: 0.03, child: MarmotSprite(pose: MarmotPose.sleeping, height: 104)),
        const SizedBox(width: 10),
        Image.asset(Wood.decoDandelion, height: 52),
      ],
    ),
  );
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow(this.label, this.icon, this.value, this.onChanged, {this.sub});
  final String label;
  final IconData icon;
  final bool value;
  final ValueChanged<bool> onChanged;
  final String? sub;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon, color: Palette.furShade, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: AppText.heading),
                if (sub != null)
                  FittedBox(fit: BoxFit.scaleDown, child: Text(sub!, style: AppText.sub.copyWith(fontSize: 14))),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeColor: Palette.cream,
            activeTrackColor: const Color(0xFF8DB55A),
            inactiveThumbColor: Palette.cream,
            inactiveTrackColor: const Color(0xFFD8B88C),
            trackOutlineColor: WidgetStateProperty.all(const Color(0xFF8A6040)),
          ),
        ],
      ),
    );
  }
}
