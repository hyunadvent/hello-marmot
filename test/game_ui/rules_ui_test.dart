import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hello_marmot/game/engine/engine.dart';
import 'package:hello_marmot/game/game_contract.dart';
import 'package:hello_marmot/game/ui/board_view.dart';
import 'package:hello_marmot/game/ui/game_controller.dart';
import 'package:hello_marmot/game/ui/game_popups.dart';
import 'package:hello_marmot/game/ui/game_screen.dart';
import 'package:hello_marmot/game/ui/stream_view.dart';
import 'package:hello_marmot/services/audio_service.dart';
import 'package:hello_marmot/services/save_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _open(WidgetTester t, int stage) async {
  await t.pumpWidget(
    MaterialApp(home: GameScreen(key: UniqueKey(), launch: StageLaunch(stage), timing: PlaybackTiming.instant)),
  );
  await t.pump();
  await t.pump(const Duration(milliseconds: 500));
}

Future<void> _ok(WidgetTester t) async {
  await t.tap(find.text('알겠어요'));
  await t.pump();
  await t.pump(const Duration(milliseconds: 500));
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AudioService.instance.disabled = true;
    await SaveService.instance.reset();
  });

  for (final size in const [Size(390, 844), Size(320, 568)]) {
    testWidgets('새 규칙 소개 팝업과 판이 넘치지 않는다 $size', (t) async {
      await t.binding.setSurfaceSize(size);
      addTearDown(() => t.binding.setSurfaceSize(null));
      for (final (stage, title) in const [(7, '냇물 등장!'), (61, '짝꿍 마멋 등장!'), (81, '안개 숫자 등장!')]) {
        await _open(t, stage);
        expect(find.text(title), findsOneWidget);
        expect(find.byType(RuleExample), findsOneWidget);
        expect(t.takeException(), isNull, reason: '$stage');
        await _ok(t);
        expect(find.text(title), findsNothing);
        expect(find.byType(StreamView), stage == 7 ? findsOneWidget : findsNothing);
        expect(find.text('둘씩 짝꿍'), stage == 61 ? findsOneWidget : findsNothing);
      }
      // 덩치 세 가지에 짝꿍 표까지 붙는 판.
      await _open(t, 94);
      expect(find.text('둘씩 짝꿍'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets('규칙이 생기기 전에 뒤 판까지 온 사람에게는 처음 만난 판에서 한 번만 소개한다', (t) async {
    await t.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await _open(t, 49);
    expect(find.text('냇물 등장!'), findsOneWidget);
    await _ok(t);
    await _open(t, 49);
    expect(find.text('냇물 등장!'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('육각형이 앞당겨지기 전에 5판을 넘긴 사람에게도 처음 만난 육각형 판에서 한 번 소개한다', (t) async {
    await t.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await _open(t, 12);
    expect(find.text('육각형 판 등장!'), findsOneWidget);
    await _ok(t);
    await _open(t, 12);
    expect(find.text('육각형 판 등장!'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('무한 모드에서 스테이지보다 먼저 만난 덩치를 한 번만 소개한다', (t) async {
    await t.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => t.binding.setSurfaceSize(null));
    Future<void> open() async {
      await t.pumpWidget(
        MaterialApp(
          home: GameScreen(
            key: UniqueKey(),
            launch: const EndlessLaunch(Difficulty.forest),
            timing: PlaybackTiming.instant,
          ),
        ),
      );
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
    }

    await open();
    expect(find.text('알겠어요'), findsOneWidget, reason: '중간 마멋');
    await _ok(t);
    expect(find.text('알겠어요'), findsOneWidget, reason: '큰 마멋');
    await _ok(t);
    expect(find.text('알겠어요'), findsNothing);
    await open();
    expect(find.text('알겠어요'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('안개 칸은 "낮은 값~높은 값"으로 보이고, 옅어지는 것으로 답이 새지 않는다', (t) async {
    await t.binding.setSurfaceSize(const Size(390, 700));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final c = GameController(launch: const StageLaunch(82), timing: PlaybackTiming.instant);
    final p = c.game!.puzzle;
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: c,
            builder: (_, __) => BoardView(controller: c, handle: BoardHandle(), onTap: (_) {}, onLongPress: (_) {}),
          ),
        ),
      ),
    );
    for (var guard = 0; guard < 500 && c.status == GameStatus.playing; guard++) {
      final h = c.game!.hint()!;
      h.action == HintAction.open || h.action == HintAction.openStart
          ? c.tapCell(h.cell)
          : c.setCookies(h.cell, h.weight);
      await t.pump(const Duration(milliseconds: 600));
      for (final e in p.fog.entries) {
        if (c.stateAt(e.key) != CellState.opened) continue;
        expect(c.numberAt(e.key), isNull);
        final tile = find.byKey(ValueKey(e.key));
        expect(find.descendant(of: tile, matching: find.text('${e.value}~${e.value + 1}')), findsOneWidget);
        final around = p.layout.neighbors[e.key];
        final found = [
          for (final n in around)
            if (c.isFedAt(n)) p.weights[n],
        ].fold(0, (a, b) => a + b);
        final unknown = around.any((n) => c.stateAt(n) == CellState.closed && !c.isFedAt(n));
        expect(c.remainingAt(e.key) == 0, !unknown || found == e.value + 1);
      }
    }
    expect(c.status, GameStatus.cleared);
    await t.pumpWidget(const SizedBox());
    c.dispose();
  });

  testWidgets('짝꿍 둘을 다 찾으면 사이에 하트가 나온다', (t) async {
    await t.binding.setSurfaceSize(const Size(390, 700));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final c = GameController(launch: const StageLaunch(61), timing: PlaybackTiming.instant);
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListenableBuilder(
            listenable: c,
            builder: (_, __) => BoardView(controller: c, handle: BoardHandle(), onTap: (_) {}, onLongPress: (_) {}),
          ),
        ),
      ),
    );
    c.tapCell(c.game!.startCell);
    await t.pump(const Duration(milliseconds: 600));
    final p = c.game!.puzzle;
    final a = p.weights.indexWhere((w) => w > 0);
    final b = p.layout.neighbors[a].firstWhere((n) => p.weights[n] > 0);
    c.setCookies(a, p.weights[a]);
    await t.pump(const Duration(milliseconds: 600));
    expect(find.byType(PairHeart), findsNothing);
    c.setCookies(b, p.weights[b]);
    await t.pump(const Duration(milliseconds: 600));
    expect(find.byType(PairHeart), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    c.dispose();
  });
}
