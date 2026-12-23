import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hello_marmot/game/engine/engine.dart';
import 'package:hello_marmot/game/game_contract.dart';
import 'package:hello_marmot/game/ui/speech_bubble.dart';
import 'package:hello_marmot/game/ui/game_controller.dart';
import 'package:hello_marmot/game/ui/game_screen.dart';
import 'package:hello_marmot/screens/daily_screen.dart';
import 'package:hello_marmot/screens/lobby_screen.dart';
import 'package:hello_marmot/services/audio_service.dart';
import 'package:hello_marmot/services/board_save.dart';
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
    expect(find.text('스테이지 3을 깨면 열려요'), findsOneWidget);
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
      expect(find.text('오늘도 하면 3일째예요'), findsOneWidget);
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
