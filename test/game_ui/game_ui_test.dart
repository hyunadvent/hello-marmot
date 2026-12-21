import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hello_marmot/game/engine/engine.dart';
import 'package:hello_marmot/game/game_contract.dart';
import 'package:hello_marmot/game/ui/game_controller.dart';
import 'package:hello_marmot/game/ui/game_screen.dart';
import 'package:hello_marmot/services/audio_service.dart';
import 'package:hello_marmot/services/save_service.dart';
import 'package:hello_marmot/tutorial/tutorial_director.dart';
import 'package:shared_preferences/shared_preferences.dart';

GameController _controller(GameLaunch l) => GameController(launch: l, timing: PlaybackTiming.instant, riceMode: false);

Future<void> _settle() => pumpEventQueue(times: 50);

/// 힌트만 따라 판을 끝까지 푼다.
Future<void> _solveByHints(GameController c) async {
  for (var guard = 0; guard < 2000 && c.status == GameStatus.playing; guard++) {
    final h = c.game!.hint();
    expect(h, isNotNull, reason: '힌트가 끊기면 안 된다');
    switch (h!.action) {
      case HintAction.openStart || HintAction.open:
        c.tapCell(h.cell);
      case HintAction.feed || HintAction.fixCookies || HintAction.removeCookies:
        c.setCookies(h.cell, h.weight);
    }
    await _settle();
  }
}

int _cell(int step, int col, int row) => row * tutorialDef(step).rows.first.length + col;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AudioService.instance.disabled = true;
    await SaveService.instance.reset();
  });

  test('스테이지 1·2를 힌트만 따라 깨면 별 3, 결과가 GameOutcome에 담긴다', () async {
    for (final n in [1, 2]) {
      final c = _controller(StageLaunch(n));
      await _solveByHints(c);
      expect(c.status, GameStatus.cleared);
      final o = c.outcome(NextAction.next);
      expect(o.cleared, isTrue);
      expect(o.stars, 3);
      expect(o.score, greaterThan(0));
      expect(o.fedMarmots.values.fold(0, (a, b) => a + b), stagePuzzle(n).composition.count);
      c.dispose();
    }
  });

  test('보기 상태가 연출 뒤 엔진과 같다 + 주머니·남은 무게', () async {
    final c = _controller(const StageLaunch(1));
    c.tapCell(c.game!.startCell);
    await _settle();
    final g = c.game!;
    for (var i = 0; i < c.cellCount; i++) {
      expect(c.stateAt(i), g.stateOf(i));
      expect(c.remainingAt(i), g.remainingAt(i));
    }
    expect(c.pouch, g.pouch);
    c.dispose();
  });

  test('마멋 칸을 열면 깨어나고, 아무것도 안 하면 도망, 하트 0이면 실패 → 이어 하기', () async {
    final c = _controller(const StageLaunch(1));
    final ends = <GameStatus>[];
    c.onEnd = ends.add;
    c.tapCell(c.game!.startCell);
    await _settle();
    final g = c.game!;
    // 숨은 마멋 칸을 차례로 열고 기다려서 도망시키기.
    final marmots = [
      for (var i = 0; i < c.cellCount; i++)
        if (g.puzzle.weights[i] > 0) i,
    ];
    for (final m in marmots) {
      if (c.status != GameStatus.playing) break;
      if (c.stateAt(m) != CellState.closed) continue;
      c.tapCell(m);
      await _settle();
      expect(c.stateAt(m), CellState.awake);
      expect(c.timerAt(m), 3);
      while (c.timerRunning && c.status == GameStatus.playing) {
        c.pass();
        await _settle();
      }
    }
    expect(c.status, GameStatus.failed);
    expect(c.hearts, 0);
    expect(ends.last, GameStatus.failed);
    c.revive();
    await _settle();
    expect(c.status, GameStatus.playing);
    expect(c.hearts, 1);
    c.dispose();
  });

  test('튜토리얼 1: 대본대로 하면 끝나고, 대본 밖 칸은 막힌다', () async {
    final c = _controller(const TutorialLaunch(1));
    var finished = false;
    final d = TutorialDirector(step: 1, controller: c, onFinish: () => finished = true);
    final start = c.game!.startCell;
    // 설명 줄에서는 판을 누를 수 없다.
    c.tapCell(start);
    await _settle();
    expect(c.started, isFalse);
    expect(d.blockedSerial, 1);
    d.next();
    c.tapCell(_cell(1, 0, 0)); // 시작 칸이 아닌 곳
    await _settle();
    expect(c.started, isFalse);
    c.tapCell(start);
    await _settle();
    expect(c.started, isTrue);
    d.next();
    d.next();
    d.next();
    // 쌀과자 메뉴는 왼쪽 위 칸에서만.
    expect(c.canOpenMenu(_cell(1, 4, 4)), isFalse);
    expect(c.canOpenMenu(_cell(1, 0, 0)), isTrue);
    c.setCookies(_cell(1, 0, 0), 1);
    await _settle();
    c.toggleRiceMode();
    await _settle();
    c.tapCell(_cell(1, 4, 4));
    await _settle();
    expect(c.status, GameStatus.cleared);
    expect(d.line.finish, isTrue);
    d.next();
    expect(finished, isTrue);
    d.dispose();
    c.dispose();
  });

  test('튜토리얼 2: 덩치 조합과 주머니로 판을 깬다', () async {
    final c = _controller(const TutorialLaunch(2));
    var finished = false;
    final d = TutorialDirector(step: 2, controller: c, onFinish: () => finished = true);
    d.next();
    c.tapCell(c.game!.startCell);
    await _settle();
    d.next(); // 주머니
    d.next(); // 2
    d.next(); // 1
    c.setCookies(_cell(2, 0, 4), 1);
    await _settle();
    c.setCookies(_cell(2, 0, 5), 1);
    await _settle();
    d.next(); // 오른쪽 2
    c.tapCell(_cell(2, 4, 4)); // 쌀과자 모드가 꺼져 있으면 여는 동작이라 막힌다
    await _settle();
    expect(c.stateAt(_cell(2, 4, 4)), CellState.closed);
    c.setCookies(_cell(2, 4, 4), 2);
    await _settle();
    expect(c.pouch, 0);
    d.next(); // 주머니 0
    for (final e in [_cell(2, 5, 4), _cell(2, 4, 5), _cell(2, 5, 5)]) {
      if (c.stateAt(e) == CellState.closed) c.tapCell(e);
      await _settle();
    }
    expect(c.status, GameStatus.cleared);
    d.next();
    expect(finished, isTrue);
    d.dispose();
    c.dispose();
  });

  Future<(GameController, TutorialDirector)> wakeInTutorial3() async {
    final c = _controller(const TutorialLaunch(3));
    final d = TutorialDirector(step: 3, controller: c);
    d.next();
    c.tapCell(c.game!.startCell);
    await _settle();
    c.tapCell(tutorialDef(3).wakeCell!);
    await _settle();
    expect(c.timerAt(tutorialDef(3).wakeCell!), 3);
    d.next(); // 깜짝 설명
    return (c, d);
  }

  test('튜토리얼 3: 3턴 안에 둘레를 먹이면 진정, 기다리기 줄을 거쳐 끝난다', () async {
    final (c, d) = await wakeInTutorial3();
    final wake = tutorialDef(3).wakeCell!;
    c.setCookies(_cell(3, 3, 5), 2);
    await _settle();
    c.setCookies(_cell(3, 5, 5), 1);
    await _settle();
    expect(c.timerAt(wake), 1);
    expect(d.line.allow, isNotNull); // 기다리기 줄
    c.pass();
    await _settle();
    expect(c.stateAt(wake), CellState.calmed);
    expect(d.failed, isFalse);
    expect(d.line.isExplain, isTrue);
    d.next();
    expect(d.line.finish, isTrue);
    d.dispose();
    c.dispose();
  });

  test('튜토리얼 3: 턴을 낭비해 도망가면 다시 해 보기로 처음부터', () async {
    final (c, d) = await wakeInTutorial3();
    final med = _cell(3, 3, 5);
    c.setCookies(med, 1);
    await _settle();
    c.setCookies(med, 3);
    await _settle();
    c.setCookies(med, 2);
    await _settle();
    expect(c.stateAt(tutorialDef(3).wakeCell!), CellState.fled);
    expect(d.failed, isTrue);
    d.retry();
    expect(d.failed, isFalse);
    expect(c.started, isFalse);
    expect(c.hearts, 3);
    d.dispose();
    c.dispose();
  });

  testWidgets('게임 화면: 시작 칸을 탭하면 열리고, 일시정지 → 지도로 GameOutcome을 돌려준다', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    GameOutcome? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder:
              (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () async {
                      result = await Navigator.of(context).push<GameOutcome>(
                        MaterialPageRoute(
                          builder: (_) => const GameScreen(launch: StageLaunch(1), timing: PlaybackTiming.instant),
                        ),
                      );
                    },
                    child: const Text('열기'),
                  ),
                ),
              ),
        ),
      ),
    );
    await tester.tap(find.text('열기'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('스테이지 1'), findsOneWidget);

    final p = stagePuzzle(1);
    // 시작 칸 위치를 칸 크기로 계산해 탭.
    final cells = find.byType(GestureDetector);
    expect(cells, findsWidgets);
    final game = createGame(const StageLaunch(1));
    final events = game.open(p.start);
    final opened = events.whereType<CellsOpened>().first.cells.length;
    await tester.tap(find.byKey(ValueKey(p.start)));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));
    // 열린 숫자 칸이 보인다.
    expect(opened, greaterThan(1));
    expect(find.byType(Text), findsWidgets);

    await tester.tap(find.bySemanticsLabel('일시정지'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('잠깐 쉬어요'), findsOneWidget);
    await tester.tap(find.text('지도로'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(result, isNotNull);
    expect(result!.cleared, isFalse);
    expect(result!.nextAction, NextAction.toMap);
  });

  testWidgets('모든 스테이지·튜토리얼·무한 모드 판이 390x844에서 오류 없이 그려진다', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final launches = <GameLaunch>[
      for (var i = 1; i <= 3; i++) TutorialLaunch(i),
      for (var i = 1; i <= stageCount; i++) StageLaunch(i),
      for (final d in Difficulty.values) EndlessLaunch(d),
    ];
    for (final l in launches) {
      await tester.pumpWidget(
        MaterialApp(home: GameScreen(key: UniqueKey(), launch: l, timing: PlaybackTiming.instant)),
      );
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.takeException(), isNull, reason: '$l');
    }
    await tester.pumpWidget(const SizedBox());
  });

  test('무한 모드: 첫 탭 칸으로 판을 만들고 그 칸을 연다', () async {
    final c = _controller(const EndlessLaunch(Difficulty.sprout));
    expect(c.game, isNull);
    final cell = 3 * c.cols + 4;
    c.tapCell(cell);
    expect(c.generating, isTrue);
    for (var i = 0; i < 200 && c.game == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    await _settle();
    expect(c.generating, isFalse);
    expect(c.game!.startCell, cell);
    expect(c.stateAt(cell), CellState.opened);
    await _solveByHints(c);
    expect(c.status, GameStatus.cleared);
    c.dispose();
  });
}
