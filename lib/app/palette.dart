import 'package:flutter/material.dart';

/// 헬로우 마멋 공용 색. 캐릭터 시트(docs/reference/design.png)의 갈색·크림·잔디 녹색 룩앤필.
/// 레이아웃·모양은 참고 UI(docs/reference/참고 UI 및 색상.png)를, 색은 이 표를 따른다.
/// 이 파일은 모든 세션이 읽기만 한다. 색을 더하려면 계획서의 "공용 파일 변경" 규칙을 따른다.
class Palette {
  Palette._();

  // 바탕
  static const cream = Color(0xFFFBF5E8); // 화면 바탕(시트 배경)
  static const creamDeep = Color(0xFFF3EAD6); // 카드 안쪽·구분 영역
  static const gridLine = Color(0xFFEDE3CC); // 바탕 격자무늬

  // 마멋
  static const outline = Color(0xFF5C3A21); // 굵은 외곽선·본문 글자
  static const fur = Color(0xFFD8A56A);
  static const furShade = Color(0xFFC08A4E);
  static const belly = Color(0xFFF4DDB0);
  static const cheek = Color(0xFFF2A3A0);

  // 잔디·흙
  static const grassLight = Color(0xFFA6D46B);
  static const grass = Color(0xFF8BC34A);
  static const grassDark = Color(0xFF5E9A35);
  static const dirtLight = Color(0xFFB98A5E);
  static const dirt = Color(0xFF9A6A43);
  static const dirtDark = Color(0xFF6E4A2E);
  static const clover = Color(0xFF6DBE5A);

  // 강조
  static const riceCracker = Color(0xFFE9C07A); // 쌀과자·주 버튼(참고 UI의 노란 출발 버튼 자리)
  static const riceCrackerDeep = Color(0xFFCF9C4C);
  static const heart = Color(0xFFE0604F);
  static const alarm = Color(0xFFE8833A); // 깜짝 타이머
  static const textSub = Color(0xFF8A6A4E);
}
