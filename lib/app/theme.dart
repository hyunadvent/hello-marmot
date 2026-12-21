import 'package:flutter/material.dart';

import 'palette.dart';

/// 앱 전체 테마. 크림 바탕, 굵은 갈색 글자·외곽선.
ThemeData buildAppTheme() {
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: 'Jua',
    colorScheme: ColorScheme.fromSeed(
      seedColor: Palette.grass,
      primary: Palette.grassDark,
      secondary: Palette.riceCracker,
      surface: Palette.cream,
    ),
    scaffoldBackgroundColor: Palette.cream,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: Palette.outline, displayColor: Palette.outline),
    dialogTheme: const DialogThemeData(backgroundColor: Colors.transparent),
    // 글자 입력 커서·선택 손잡이는 나무 갈색.
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: Color(0xFF5E3E26),
      selectionColor: Color(0x66F4CB6C),
      selectionHandleColor: Color(0xFFCEA06E),
    ),
  );
}

/// 자주 쓰는 글자 모양. Jua는 굵기가 하나라 굵게(fontWeight)를 주지 않는다.
class AppText {
  AppText._();

  static const title = TextStyle(color: Palette.outline, fontSize: 24);
  static const heading = TextStyle(color: Palette.outline, fontSize: 18);
  static const body = TextStyle(color: Palette.outline, fontSize: 15);
  static const sub = TextStyle(color: Palette.textSub, fontSize: 13);
}
