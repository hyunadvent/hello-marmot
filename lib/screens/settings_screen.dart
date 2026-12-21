import 'package:flutter/material.dart';

import '../app/palette.dart';
import '../app/theme.dart';
import '../app/widgets/widgets.dart';
import '../services/audio_service.dart';
import '../services/save_models.dart';
import '../services/save_service.dart';
import 'game_flow.dart';
import 'title_screen.dart';

/// 설정. 게임 중 일시정지 메뉴에서도 `Navigator.push`로 열 수 있다.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _set(GameSettings s) async {
    await SaveService.instance.updateSettings(s);
    await AudioService.instance.applySettings();
  }

  Future<void> _reset(BuildContext context) async {
    final ok = await showConfirmPopup(
      context,
      title: '데이터 초기화',
      message: '진행, 별, 기록, 도감, 설정이\n모두 지워져요.\n정말 처음부터 시작할까요?',
      okLabel: '초기화',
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
                      const WoodRibbon(title: '설정', fontSize: 21),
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
                Flexible(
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
                              '남은 무게 옅게 보기',
                              Icons.visibility_rounded,
                              s.dimRemaining,
                              (v) => _set(s.copyWith(dimRemaining: v)),
                              sub: '이미 다 채운 숫자를 흐리게 보여 줘요',
                            ),
                            _SwitchRow(
                              '쌀과자 모드 기본값',
                              Icons.cookie_rounded,
                              s.riceModeDefault,
                              (v) => _set(s.copyWith(riceModeDefault: v)),
                              sub: '판을 시작할 때 쌀과자 모드를 켜 둬요',
                            ),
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
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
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
                if (sub != null) Text(sub!, style: AppText.sub.copyWith(fontSize: 14)),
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
