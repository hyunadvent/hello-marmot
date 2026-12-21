import 'package:flutter/material.dart';

import '../palette.dart';
import '../theme.dart';
import 'marmot_button.dart';

/// 팝업 틀: 크림 카드 + 굵은 외곽선 + 제목 띠.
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
        child: Container(
          width: 320,
          margin: const EdgeInsets.symmetric(horizontal: 24),
          decoration: BoxDecoration(
            color: Palette.cream,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: Palette.outline, width: 4),
            boxShadow: const [BoxShadow(color: Colors.black26, offset: Offset(0, 6), blurRadius: 0)],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                color: Palette.grass,
                padding: const EdgeInsets.symmetric(vertical: 12),
                alignment: Alignment.center,
                child: Text(
                  title,
                  style: const TextStyle(color: Palette.cream, fontSize: 22, fontWeight: FontWeight.w900),
                ),
              ),
              const Divider(height: 3, thickness: 3, color: Palette.outline),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
                child: DefaultTextStyle(style: AppText.body, textAlign: TextAlign.center, child: child),
              ),
              if (actions.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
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
    transitionBuilder: (_, anim, __, w) => ScaleTransition(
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
    actions: (ctx) => [
      PrimaryButton(label: okLabel, height: 52, fontSize: 20, onPressed: () => Navigator.pop(ctx, true)),
      SecondaryButton(label: cancelLabel, green: false, onPressed: () => Navigator.pop(ctx, false)),
    ],
  );
  return r ?? false;
}
