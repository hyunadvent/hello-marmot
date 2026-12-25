import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hello_marmot/game/engine/engine.dart';
import 'package:hello_marmot/game/game_contract.dart';
import 'package:hello_marmot/game/ui/board_view.dart';
import 'package:hello_marmot/game/ui/game_controller.dart';
import 'package:hello_marmot/game/ui/game_screen.dart';
import 'package:hello_marmot/screens/stage_map_screen.dart';
import 'package:hello_marmot/services/audio_service.dart';
import 'package:hello_marmot/services/board_save.dart';
import 'package:hello_marmot/services/save_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final save = SaveService.instance;

  // 넘침을 실제 글꼴 너비로 본다.
  setUpAll(() async {
    final loader = FontLoader('Jua')..addFont(rootBundle.load('assets/fonts/Jua-Regular.ttf'));
    await loader.load();
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AudioService.instance.disabled = true;
    await save.reset();
  });
  tearDown(() => SaveService.now = DateTime.now);

  /// 시작 칸만 연 판을 이어서, 힌트대로 끝까지 깨고 결과 창까지 간다.
  Future<GameOutcome> win(WidgetTester t, GameLaunch launch, MarmotGame g) async {
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await BoardSave.instance.put(launch, g.toSave(), 5);
    await t.pumpWidget(
      MaterialApp(home: GameScreen(key: UniqueKey(), launch: launch, timing: PlaybackTiming.instant)),
    );
    await t.pump(const Duration(milliseconds: 500));
    final c = t.widget<BoardView>(find.byType(BoardView)).controller;
    for (var i = 0; i < 400 && c.status == GameStatus.playing; i++) {
      final h = c.game!.hint()!;
      switch (h.action) {
        case HintAction.openStart || HintAction.open:
          c.tapCell(h.cell);
        case HintAction.feed || HintAction.fixCookies || HintAction.removeCookies:
          c.setCookies(h.cell, h.weight);
      }
      await t.pump(const Duration(milliseconds: 20));
    }
    expect(c.status, GameStatus.cleared);
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(t.takeException(), isNull);
    return c.outcome(NextAction.next);
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 3));
  }

  testWidgets('무한 모드 결과 창이 굴 별을 알리고, 하루치를 다 받으면 그렇게 말한다', (t) async {
    const launch = EndlessLaunch(Difficulty.sprout);
    for (final (n, text) in const [
      (1, '굴 꾸미기 별 1개! (오늘 1/3)'),
      (2, '굴 꾸미기 별 1개! (오늘 2/3)'),
      (3, '굴 꾸미기 별 1개! (오늘 3/3)'),
      (3, '오늘 받을 굴 별 3개를 다 모았어요'),
    ]) {
      final g = createGame(launch, startCell: 12, seed: 5);
      g.open(g.startCell);
      final o = await win(t, launch, g);
      expect(find.text(text), findsOneWidget);
      expect(save.data.bonus.total, n * 3, reason: '굴 별 1개와 힌트 없이·한 번에 2개');
      await save.applyOutcome(o); // 화면이 닫히며 같은 결과가 한 번 더 온다
      expect(save.data.bonus.total, n * 3, reason: '두 번 주지 않는다');
      await close(t);
    }
    expect(save.data.totalStars, 0);
  });

  testWidgets('오늘의 마멋 7일째 결과 창이 도장·연속 별을 알린다', (t) async {
    final day = DateTime(2026, 12, 21);
    for (var i = 6; i >= 1; i--) {
      save.data.daily.clear(DateTime(2026, 12, 21 - i), 1);
    }
    final launch = DailyLaunch(day);
    final g = MarmotGame(dailyPuzzle(day))..open(dailyPuzzle(day).start);
    await win(t, launch, g);
    expect(find.text('오늘 도장 선물! 굴 꾸미기 별 7개'), findsOneWidget);
    expect(save.data.bonus.total, 9);
    await close(t);
  });

  for (final s in const [Size(390, 844), Size(320, 568)]) {
    testWidgets('무한 모드 고르기 창에 오늘 남은 굴 별이 보이고 넘치지 않는다 $s', (t) async {
      t.view.physicalSize = s;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      for (var i = 1; i <= 6; i++) {
        save.data.stageStars[i] = 3;
      }
      save.data.bonus.addEndless(SaveService.now());
      await t.pumpWidget(const MaterialApp(home: StageMapScreen()));
      await t.pump(const Duration(milliseconds: 400));
      await t.tap(find.textContaining('무한 모드').first);
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(find.text('깨면 굴 꾸미기 별 1개 (오늘 2개 남음)'), findsOneWidget);
      expect(t.takeException(), isNull);
      await close(t);
    });
  }
}
