import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hello_marmot/game/engine/engine.dart';
import 'package:hello_marmot/game/game_contract.dart';
import 'package:hello_marmot/game/ui/board_view.dart';
import 'package:hello_marmot/game/ui/game_controller.dart';
import 'package:hello_marmot/game/ui/game_screen.dart';
import 'package:hello_marmot/services/audio_service.dart';
import 'package:hello_marmot/services/save_service.dart';
import 'package:hello_marmot/tutorial/tutorial_director.dart';
import 'package:shared_preferences/shared_preferences.dart';

GameController _controller(GameLaunch l) => GameController(launch: l, timing: PlaybackTiming.instant);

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

  test('마멋 칸을 열면 바로 도망, 하트 0이면 실패 → 이어 하기', () async {
    final c = _controller(const StageLaunch(2)); // 마멋 4마리: 세 마리가 도망가도 한 마리 남는다
    final ends = <GameStatus>[];
    c.onEnd = ends.add;
    c.tapCell(c.game!.startCell);
    await _settle();
    final g = c.game!;
    final marmots = [
      for (var i = 0; i < c.cellCount; i++)
        if (g.puzzle.weights[i] > 0) i,
    ];
    for (final m in marmots) {
      if (c.status != GameStatus.playing) break;
      c.tapCell(m);
      await _settle();
      expect(c.stateAt(m), CellState.fled);
      expect(c.timerRunning, isFalse);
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

  test('칸을 열면 진동이 오고, 진동 설정을 끄면 오지 않는다', () async {
    final buzz = <Object?>[];
    final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    m.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') buzz.add(call.arguments);
      return null;
    });
    addTearDown(() => m.setMockMethodCallHandler(SystemChannels.platform, null));
    var c = _controller(const StageLaunch(1));
    c.tapCell(c.game!.startCell);
    await _settle();
    expect(buzz, ['HapticFeedbackType.mediumImpact']);
    c.dispose();

    buzz.clear();
    await SaveService.instance.updateSettings(SaveService.instance.settings.copyWith(haptic: false));
    c = _controller(const StageLaunch(1));
    c.tapCell(c.game!.startCell);
    await _settle();
    expect(buzz, isEmpty);
    c.dispose();
  });

  test('마지막 마멋을 찾으면 남은 칸이 가까운 곳부터 차례로 열린다', () async {
    final c = _controller(const StageLaunch(11));
    c.tapCell(c.game!.startCell);
    await _settle();
    final marmots = [
      for (var i = 0; i < c.cellCount; i++)
        if (c.weightAt(i) > 0) i,
    ];
    final last = marmots.removeLast();
    for (final i in marmots) {
      c.setCookies(i, c.weightAt(i));
      await _settle();
    }
    expect(c.status, GameStatus.playing);
    final before = [for (var i = 0; i < c.cellCount; i++) c.stateAt(i)];
    expect(c.weightAt(last), greaterThan(0));
    final order = <int>[];
    c.addListener(() {
      for (final i in c.sweeping) {
        if (!order.contains(i)) order.add(i);
      }
    });
    c.setCookies(last, c.weightAt(last));
    await _settle();
    expect(c.status, GameStatus.cleared);
    expect(order.toSet(), {
      for (var i = 0; i < c.cellCount; i++)
        if (before[i] == CellState.closed && c.weightAt(i) == 0) i,
    });
    double far(int i) {
      final dx = (i % c.cols - last % c.cols).toDouble(), dy = (i ~/ c.cols - last ~/ c.cols).toDouble();
      return sqrt(dx * dx + dy * dy).roundToDouble();
    }
    for (var k = 1; k < order.length; k++) {
      expect(far(order[k]), greaterThanOrEqualTo(far(order[k - 1])));
    }
    expect(c.outcome(NextAction.next).stars, 3);
    c.dispose();
  });

  test('튜토리얼 1: 대본대로 하면 끝나고, 대본 밖 칸은 막힌다', () async {
    final c = _controller(const TutorialLaunch(1));
    var finished = false;
    final d = TutorialDirector(step: 1, controller: c, onFinish: () => finished = true);
    final start = c.game!.startCell;
    // 설명 줄에서 판을 누르면 칸은 열리지 않고 "다음"처럼 넘어간다.
    c.tapCell(start);
    await _settle();
    expect(c.started, isFalse);
    expect(d.index, 1);
    c.tapCell(_cell(1, 0, 0)); // 시작 칸이 아닌 곳: 동작 줄에서는 막히고 말풍선이 흔들린다.
    await _settle();
    expect(c.started, isFalse);
    expect(d.blockedSerial, 1);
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
    expect(c.isFedAt(_cell(1, 0, 0)), isTrue); // 숫자 1로 확정된 칸이라 마멋이 나와 먹는다.
    expect([c.totalOf(1), c.remainingOf(1), c.totalOf(2)], [2, 1, 0]); // 판 위 남은 마멋 수가 준다.
    d.next(); // 냠냠 설명
    c.tapCell(_cell(1, 4, 4)); // 톡 누르기는 여는 동작이라 막힌다
    await _settle();
    expect(c.stateAt(_cell(1, 4, 4)), CellState.closed);
    expect(c.canOpenMenu(_cell(1, 4, 4)), isTrue);
    c.setCookies(_cell(1, 4, 4), 1);
    await _settle();
    expect(c.status, GameStatus.cleared);
    expect(d.line.finish, isTrue);
    d.next();
    expect(finished, isTrue);
    d.dispose();
    c.dispose();
  });

  test('작은 마멋만 나오는 판은 쌀과자 1개만 고를 수 있고, 다시 누르면 바로 회수', () {
    final c = _controller(const StageLaunch(1));
    expect([for (var n = 1; n <= 3; n++) c.canPlaceCount(n)], [true, false, false]);
    expect(c.nextCookieCount(0), 1);
    expect(c.nextCookieCount(1), 0);
    c.dispose();
    final ten = _controller(const StageLaunch(10));
    expect([for (var n = 1; n <= 3; n++) ten.canPlaceCount(n)], [true, false, false]);
    final mid = _controller(const StageLaunch(11));
    expect([for (var n = 1; n <= 3; n++) mid.canPlaceCount(n)], [true, true, false]);
    expect([mid.nextCookieCount(1), mid.nextCookieCount(2)], [2, 0]);
    expect([mid.totalOf(1), mid.totalOf(2), mid.totalOf(3)], [8, 1, 0]);
    ten.dispose();
    mid.dispose();
  });

  test('튜토리얼 2: 숫자를 이어 보고 주머니로 판을 깬다', () async {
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
    d.next(); // 오른쪽 1
    c.tapCell(_cell(2, 4, 4)); // 톡 누르기는 여는 동작이라 막힌다
    await _settle();
    expect(c.stateAt(_cell(2, 4, 4)), CellState.closed);
    c.setCookies(_cell(2, 4, 4), 1);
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

  test('튜토리얼 3: 일부러 연 마멋은 바로 도망가고, 설명을 거쳐 끝난다', () async {
    final c = _controller(const TutorialLaunch(3));
    final d = TutorialDirector(step: 3, controller: c);
    d.next();
    c.tapCell(c.game!.startCell);
    await _settle();
    final wake = tutorialDef(3).wakeCell!;
    c.tapCell(wake);
    await _settle();
    expect(c.stateAt(wake), CellState.fled);
    expect(c.hearts, 2);
    expect(d.failed, isFalse);
    expect(d.line.isExplain, isTrue);
    d.next();
    d.next();
    d.next(); // 확실할 때만 놓자
    expect(d.line.finish, isTrue);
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

  testWidgets('칸 누르기: 짧게 톡은 열기, 길게 누르려다 일찍 떼면 아무 일 없음, 240ms 이상은 쌀과자 메뉴', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    var taps = 0, longs = 0;
    final c = _controller(const StageLaunch(1));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BoardView(controller: c, handle: BoardHandle(), onTap: (_) => taps++, onLongPress: (_) => longs++),
        ),
      ),
    );
    final cell = find.byKey(const ValueKey(0));
    Future<void> press(int ms) async {
      final g = await tester.startGesture(tester.getCenter(cell));
      await tester.pump(Duration(milliseconds: ms));
      await g.up();
      await tester.pump(const Duration(milliseconds: 50));
    }

    await press(80);
    expect([taps, longs], [1, 0]);
    await press(220); // 메뉴를 띄우려다 일찍 뗌: 열지 않는다
    expect([taps, longs], [1, 0]);
    await press(260);
    expect([taps, longs], [1, 1]);
    c.dispose();
  });

  for (final stage in [21, 40, 60, 100]) {
    testWidgets('육각형 판(스테이지 $stage): 칸이 서로 겹치는 귀퉁이에서도 보이는 육각형의 칸이 눌린다', (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final c = _controller(StageLaunch(stage));
      final handle = BoardHandle();
      final taps = <int>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: BoardView(controller: c, handle: handle, onTap: taps.add, onLongPress: (_) {})),
        ),
      );
      final board = tester.getRect(find.byType(BoardView));
      for (var i = 0; i < c.cellCount; i++) {
        final r = handle.globalRectOf(i)!;
        expect(board.contains(r.topLeft) && board.contains(r.bottomRight), isTrue, reason: '칸 $i 잘림');
        // 가운데, 그리고 이웃 칸의 사각형과 겹치는 위·아래 꼭짓점 바로 안쪽.
        for (final p in [r.center, r.topCenter + const Offset(0, 6), r.bottomCenter - const Offset(0, 6)]) {
          taps.clear();
          await tester.tapAt(p);
          await tester.pump();
          expect(taps, [i], reason: '칸 $i 자리 $p');
        }
      }
      await tester.pumpWidget(const SizedBox());
      c.dispose();
    });
  }

  testWidgets('육각형 판이 처음 나오는 스테이지는 소개 팝업을 띄운다', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      const MaterialApp(home: GameScreen(launch: StageLaunch(21), timing: PlaybackTiming.instant)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('육각형 판 등장!'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('알겠어요'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('육각형 판 등장!'), findsNothing);
    await tester.pumpWidget(const SizedBox());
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
