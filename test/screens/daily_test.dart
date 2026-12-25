import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hello_marmot/game/engine/engine.dart';
import 'package:hello_marmot/game/game_contract.dart';
import 'package:hello_marmot/game/ui/speech_bubble.dart';
import 'package:hello_marmot/game/ui/game_controller.dart';
import 'package:hello_marmot/game/ui/game_screen.dart';
import 'package:hello_marmot/screens/burrow_screen.dart';
import 'package:hello_marmot/screens/daily_screen.dart';
import 'package:hello_marmot/screens/lobby_screen.dart';
import 'package:hello_marmot/services/audio_service.dart';
import 'package:hello_marmot/services/board_save.dart';
import 'package:hello_marmot/services/burrow.dart';
import 'package:hello_marmot/services/daily_progress.dart';
import 'package:hello_marmot/services/save_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _today = DateTime(2026, 12, 21, 9); // 월요일

GameOutcome _outcome(GameLaunch l, {bool cleared = true, int stars = 2}) => GameOutcome(
  launch: l,
  cleared: cleared,
  stars: stars,
  score: 1000,
  seconds: 75,
  fedMarmots: const {1: 3},
  nextAction: NextAction.toMap,
);

void main() {
  final save = SaveService.instance;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AudioService.instance.disabled = true;
    dailyNow = () => _today;
    await save.reset();
    await save.load();
  });
  tearDown(() => dailyNow = DateTime.now);

  Future<void> unlock() async {
    for (final n in [1, 2, 3]) {
      await save.applyOutcome(_outcome(StageLaunch(n)));
    }
  }

  void size(WidgetTester t, Size s) {
    t.view.physicalSize = s;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
  }

  testWidgets('로비 입구: 스테이지 3을 깨기 전에는 잠겨 있다', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: LobbyScreen()));
    await tester.pump();
    expect(find.text('3판 깨면 열려요'), findsOneWidget);
    await tester.tap(find.text('오늘의 마멋'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(DailyScreen), findsNothing);
  });

  for (final s in const [Size(390, 844), Size(320, 568)]) {
    testWidgets('로비 → 오늘의 마멋 화면이 넘치지 않는다 $s', (tester) async {
      size(tester, s);
      await unlock();
      save.data.daily
        ..clear(DateTime(2026, 12, 18), 3)
        ..clear(DateTime(2026, 12, 20), 1);
      await tester.pumpWidget(const MaterialApp(home: LobbyScreen()));
      await tester.pump();
      expect(find.text(s.height < 700 ? '별 최대 7개!' : '오늘도 하면 3일째, 별 최대 7개!'), findsOneWidget);
      await tester.tap(find.text('오늘의 마멋'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(DailyScreen), findsOneWidget);
      expect(find.text('2일 연속'), findsOneWidget);
      expect(find.text('시작!'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('풀던 판은 나가도 남고, 다시 들어오면 이어지며 실패로 적히지 않는다', (tester) async {
    size(tester, const Size(390, 844));
    final launch = DailyLaunch(_today);
    GameOutcome? out;
    Future<void> open() async {
      await tester.pumpWidget(const MaterialApp(home: Scaffold()));
      final nav = tester.state<NavigatorState>(find.byType(Navigator));
      nav
          .push<GameOutcome>(
            MaterialPageRoute(builder: (_) => GameScreen(launch: launch, timing: PlaybackTiming.instant)),
          )
          .then((o) => out = o);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    final g = MarmotGame(dailyPuzzle(_today))..open(dailyPuzzle(_today).start);
    await BoardSave.instance.put(launch, g.toSave(), 42);
    await open();
    expect(find.text(keepWords('풀던 판을 이어서 해요!')), findsOneWidget);
    expect(find.text('00:42'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('일시정지'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('나가기'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(out, isNotNull);
    await save.applyOutcome(out!);
    expect(save.data.records, isEmpty);
    // 다시 읽어도 남아 있다.
    await BoardSave.instance.load();
    expect(BoardSave.instance.find(launch)!.seconds, greaterThanOrEqualTo(42));
    expect(BoardSave.instance.find(DailyLaunch(DateTime(2026, 12, 22))), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });

  for (final sz in const [Size(390, 844), Size(320, 568)]) {
    testWidgets('도장을 받으면 받은 별이 내역과 함께 보인다 $sz', (tester) async {
      size(tester, sz);
      await unlock();
      // 연속 7일이면서 이번 달 10번째 도장이 되는 날.
      for (final n in [10, 11, 12, 15, 16, 17, 18, 19, 20]) {
        save.data.daily.clear(DateTime(2026, 12, n), 1);
      }
      save.data.daily.naps = 0;
      final gift = save.data.daily.giftIfCleared(_today);
      expect((gift.stamp, gift.month), (2, 20));
      await tester.pumpWidget(const MaterialApp(home: DailyScreen()));
      await tester.pump();
      expect(find.text('오늘 한 판이면 별 최대 ${5 + gift.total}개'), findsOneWidget);
      expect(find.text('다음 도장을 찍으면 별 20개를 더 받아요'), findsOneWidget);
      await tester.tap(find.text('시작!'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      tester.state<NavigatorState>(find.byType(Navigator)).pop(_outcome(DailyLaunch(_today)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pump(const Duration(milliseconds: 800));
      await tester.pump(const Duration(milliseconds: 800));
      expect(find.text('굴 꾸미기 별 ${gift.total}개'), findsOneWidget);
      expect(find.text('오늘 도장 선물: 별 2개'), findsOneWidget);
      expect(find.text('이번 달 도장 10개 선물: 별 20개'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('좋아요'));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('내일도 한 판이면 별 최대 7개'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    });
  }

  for (final sz in const [Size(390, 844), Size(320, 568)]) {
    testWidgets('도장으로 살 다음 가구를 알리고 누르면 굴로 간다 $sz', (tester) async {
      size(tester, sz);
      for (var i = 1; i <= 5; i++) {
        save.data.stageStars[i] = 3;
      }
      Future<void> show(int stamps, Iterable<BurrowItem> owned) async {
        await tester.pumpWidget(const SizedBox());
        save.data.daily.stars
          ..clear()
          ..addAll({for (var i = 1; i <= stamps; i++) DailyProgress.keyOf(DateTime(2026, 10, i)): 1});
        save.data.burrow.owned
          ..clear()
          ..addAll(owned.map((i) => i.id));
        await tester.pumpWidget(const MaterialApp(home: DailyScreen()));
        await tester.pump();
        expect(tester.takeException(), isNull);
      }

      final first = stampItems.first;
      await show(2, const []);
      expect(find.text('도장 2/5 - 3개 더 모아요'), findsOneWidget);
      await show(50, stampItems);
      expect(find.text('도장 가구를 다 모았어요!'), findsOneWidget);
      await show(5, const []);
      expect(find.text('도장 5개로 지금 놓을 수 있어요!'), findsOneWidget);
      await tester.tap(find.text(first.name));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(BurrowScreen), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 3));
    });
  }

  test('오늘의 마멋을 깨면 도장 결과가 한 번 나온다', () async {
    await save.applyOutcome(_outcome(DailyLaunch(_today)));
    expect(save.data.daily.isDone(_today), isTrue);
    expect(save.data.records.single.title, '오늘의 마멋');
    expect(save.takeDailyClear()!.streak, 1);
    expect(save.takeDailyClear(), isNull);
    await save.applyOutcome(_outcome(DailyLaunch(_today), stars: 3));
    expect(save.takeDailyClear(), isNull);
    expect(save.data.daily.starsOn(_today), 3);
  });
}
