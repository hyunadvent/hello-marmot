import 'package:flutter/material.dart';

import '../theme.dart';
import 'marmot_button.dart';
import 'wood.dart';

/// 팝업 틀: 나무 테 크림 카드 + 위에 걸친 나무 리본 제목.
/// 직접 쓰기보다 [showMarmotPopup]·[showConfirmPopup]을 쓴다.
class MarmotPopup extends StatelessWidget {
  const MarmotPopup({super.key, required this.title, required this.child, this.actions = const []});

  final String title;
  final Widget child;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Material(
        color: Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: SizedBox(
            width: 320,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.topCenter,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 22),
                  child: WoodBox(
                    radius: 28,
                    rimWidth: 6,
                    depth: 5,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 34, 20, 8),
                          child: DefaultTextStyle(
                            style: AppText.body.copyWith(color: Wood.text, fontSize: 16, height: 1.4),
                            textAlign: TextAlign.center,
                            child: child,
                          ),
                        ),
                        if (actions.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (var i = 0; i < actions.length; i++) ...[
                                  if (i > 0) const SizedBox(height: 8),
                                  actions[i],
                                ],
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                WoodRibbon(title: title, fontSize: 20, minWidth: 220),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 팝업을 띄운다. [actions]는 보통 [PrimaryButton]·[SecondaryButton] 목록이고,
/// 팝업을 닫으려면 버튼에서 `Navigator.pop(context, 값)`을 부른다.
Future<T?> showMarmotPopup<T>(
  BuildContext context, {
  required String title,
  required Widget child,
  required List<Widget> Function(BuildContext) actions,
  bool barrierDismissible = true,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: title,
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 160),
    transitionBuilder:
        (_, anim, __, w) => ScaleTransition(
          scale: CurvedAnimation(parent: anim, curve: Curves.easeOutBack),
          child: FadeTransition(opacity: anim, child: w),
        ),
    pageBuilder: (ctx, _, __) => MarmotPopup(title: title, actions: actions(ctx), child: child),
  );
}

/// 예/아니오 확인 팝업. 확인하면 true.
Future<bool> showConfirmPopup(
  BuildContext context, {
  required String title,
  required String message,
  String okLabel = '확인',
  String cancelLabel = '취소',
}) async {
  final r = await showMarmotPopup<bool>(
    context,
    title: title,
    child: Text(message),
    actions:
        (ctx) => [
          PrimaryButton(label: okLabel, height: 52, fontSize: 20, onPressed: () => Navigator.pop(ctx, true)),
          SecondaryButton(label: cancelLabel, green: false, onPressed: () => Navigator.pop(ctx, false)),
        ],
  );
  return r ?? false;
}
