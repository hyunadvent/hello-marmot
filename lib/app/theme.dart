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
    textTheme: base.textTheme.apply(
      bodyColor: Palette.outline,
      displayColor: Palette.outline,
    ),
    dialogTheme: const DialogThemeData(backgroundColor: Colors.transparent),
  );
}

/// 자주 쓰는 글자 모양.
class AppText {
  AppText._();

  static const title = TextStyle(
    color: Palette.outline,
    fontSize: 24,
    fontWeight: FontWeight.w900,
  );
  static const heading = TextStyle(
    color: Palette.outline,
    fontSize: 18,
    fontWeight: FontWeight.w800,
  );
  static const body = TextStyle(
    color: Palette.outline,
    fontSize: 15,
    fontWeight: FontWeight.w600,
  );
  static const sub = TextStyle(
    color: Palette.textSub,
    fontSize: 13,
    fontWeight: FontWeight.w600,
  );
}
