import '../../app/widgets/wood.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/palette.dart';
import '../../art/art_assets.dart';
import '../../art/marmot_sprite.dart';
import '../../screens/friend_popup.dart';
import '../../screens/game_flow.dart';
import '../../screens/settings_screen.dart';
import '../../services/save_models.dart';
import '../../services/audio_service.dart';
import '../../services/board_save.dart';
import '../../services/next_goal.dart';
import '../../services/win_streak.dart';
import '../../services/haptic_service.dart';
import '../../services/save_service.dart';
import '../../tutorial/tutorial_director.dart';
import '../../tutorial/tutorial_overlay.dart';
import '../engine/engine.dart';
import '../game_contract.dart';
import 'board_view.dart';
import 'clear_banner.dart';
import 'cookie_menu.dart';
import 'game_art.dart';
import 'game_controller.dart';
import 'game_popups.dart';
import 'hud.dart';
import 'hurt_fx.dart';
import 'speech_bubble.dart';

/// 게임 화면. 계약: 생성자 `GameScreen({required GameLaunch launch})`,
/// 끝나면 `Navigator.pop(context, GameOutcome)`.
class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.launch, this.timing = const PlaybackTiming()});

  final GameLaunch launch;

  /// 연출 속도(테스트에서 줄인다).
  final PlaybackTiming timing;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with WidgetsBindingObserver {
  late final GameController _c = _makeController();
  TutorialDirector? _tutorial;
  final _board = BoardHandle();
  final _hud = HudKeys();
  final _stackKey = GlobalKey();
  int? _menuCell;
  bool _leaving = false;

  /// "완벽해요!" 큰 글자가 떠 있는 동안 기다리는 것.
  Completer<void>? _banner;

  GameLaunch get launch => widget.launch;

  /// 풀던 판을 되살렸는지.
  bool _resumed = false;

  /// 이 판을 시작한 것으로 적었는지(한 번에 깼는지 보려고).
  bool _startMarked = false;

  /// 힌트 없이 깨면 추가 별을 받는 판인지.
  late final bool _hintStar = SaveService.instance.skillFor(launch).noHint;

  GameController _makeController() {
    final saved = BoardSave.instance.find(launch);
    if (saved != null) {
      final g = MarmotGame.fromSave(saved.game, expected: boardSpecFor(launch).puzzle);
      if (g != null) {
        _resumed = true;
        return GameController(launch: launch, timing: widget.timing, resume: g, resumeSeconds: saved.seconds, hintUsed: saved.hinted);
      }
    }
    final l = launch;
    final d = SaveService.instance.data;
    return GameController(
      launch: l,
      timing: widget.timing,
      gift:
          l is StageLaunch
              ? WinStreak.giftAt(stage: l.stage, highestCleared: d.highestCleared, streak: d.winStreak)
              : 0,
    );
  }

  /// 한 수를 둘 때마다, 그리고 멈추거나 나갈 때 판을 남긴다. 끝난 판이면 지운다.
  void _saveBoard() {
    final g = _c.game;
    if (_tutorial != null || g == null || !g.started) return;
    if (!_startMarked) {
      _startMarked = true;
      if (!_resumed) SaveService.instance.markStart(launch);
    }
    BoardSave.instance.put(launch, g.toSave(), _c.elapsedSeconds, hinted: _c.hintUsed);
  }

  /// 이 판에 걸린 연속 성공(이미 깬 스테이지나 다른 모드는 세지 않아 null).
  int? get _streak {
    final l = launch;
    final d = SaveService.instance.data;
    return l is StageLaunch && l.stage > d.highestCleared ? d.winStreak : null;
  }

  String get _leaveLabel => launch is DailyLaunch ? '나가기' : '지도로';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _c.onEnd = _onEnd;
    final l = launch;
    if (l is TutorialLaunch) {
      _tutorial = TutorialDirector(step: l.step, controller: _c, onFinish: _finishTutorial);
    } else {
      _c.onSettled = _saveBoard;
      _c.onHintUsed = _saveBoard;
    }
    AudioService.instance.playBgm();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _precache();
      _introduce();
    });
  }

  /// 다른 앱·탭으로 넘어가면 시간이 흐르지 않게 저절로 잠깐 멈춘다.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.hidden && state != AppLifecycleState.paused) return;
    _saveBoard();
    if (_c.started && !_c.paused && _c.status == GameStatus.playing) _pause();
  }

  /// 새 덩치(31판 중간 마멋, 91판 큰 마멋)·새 판 모양(4판 육각형)·새 규칙(7판 냇물 등)이 처음 나오면 소개 팝업을 띄운다.
  Future<void> _introduce() async {
    if (_resumed) {
      _c.resumeClock();
      _c.showToast('풀던 판을 이어서 해요!');
      return;
    }
    final l = launch;
    if (l is DailyLaunch || l is EndlessLaunch) return _introduceUnseen();
    if (l is! StageLaunch || !mounted) return;
    final w = newWeightAt(l.stage);
    final seen = SaveService.instance.data.daily.seen;
    // 육각형이 뒤 판에서 나오던 때 이미 여기를 지나온 사람도 처음 만난 판에서 한 번 소개한다.
    final hex = isFirstHexStage(l.stage) || (_c.layout.isHex && !seen.contains('hex'));
    // 그 규칙을 배우는 판이거나, 규칙이 생기기 전에 이미 뒤 판까지 온 사람이 처음 만났을 때.
    final rules = [
      for (final k in ruleKindsOf(l.stage))
        if (newRuleAt(l.stage) == k || !seen.contains(k.name)) k,
    ];
    if (w == null && !hex && rules.isEmpty) return;
    _c.pauseClock();
    for (final k in rules) {
      if (!mounted) return;
      await showRuleIntroPopup(context, k);
      await SaveService.instance.markDailySeen(k.name);
    }
    if (!mounted) return;
    if (hex) {
      await showHexIntroPopup(context);
      await SaveService.instance.markDailySeen('hex');
    }
    if (w != null && mounted) await showNewMarmotPopup(context, MarmotSize.fromWeight(w));
    if (mounted) _c.resumeClock();
  }

  /// 오늘의 마멋이나 무한 모드에서 스테이지보다 먼저 만난 덩치·판 모양을 한 번만 소개한다.
  Future<void> _introduceUnseen() async {
    final d = SaveService.instance.data;
    final comp = _c.spec.composition;
    final hexStage = stageSpecs.indexWhere((s) => s.isHex) + 1;
    int firstStageWith(int w) => stageSpecs.indexWhere((s) => (w == 2 ? s.medium : s.large) > 0) + 1;
    bool isNew(String what, int stage) => d.highestCleared < stage && !d.daily.seen.contains(what);
    final hex = _c.layout.isHex && isNew('hex', hexStage);
    final weights = [
      if (comp.medium > 0 && isNew('2', firstStageWith(2))) 2,
      if (comp.large > 0 && isNew('3', firstStageWith(3))) 3,
    ];
    if (!mounted || (!hex && weights.isEmpty)) return;
    _c.pauseClock();
    if (hex) {
      await showHexIntroPopup(context);
      await SaveService.instance.markDailySeen('hex');
    }
    for (final w in weights) {
      if (!mounted) return;
      await showNewMarmotPopup(context, MarmotSize.fromWeight(w));
      await SaveService.instance.markDailySeen('$w');
    }
    if (mounted) _c.resumeClock();
  }

  void _precache() {
    if (!mounted) return;
    if (_c.layout.isHex) {
      for (final p in [GameArt.hexBoard(_c.layout.hexSize), ...GameArt.hexAll]) {
        precacheImage(AssetImage(p), context).catchError((_) {});
      }
    }
    for (final p in [...ArtAssets.all, ...GameArt.all]) {
      if (p.contains('/peek_') ||
          p.contains('_fleeing') ||
          p.contains('/walk_') ||
          p.contains('_sleeping') ||
          GameArt.all.contains(p)) {
        precacheImage(AssetImage(p), context).catchError((_) {});
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tutorial?.dispose();
    _c.dispose();
    super.dispose();
  }

  String get _title => switch (launch) {
    TutorialLaunch(:final step) => '튜토리얼 $step - ${tutorialDef(step).title}',
    StageLaunch(:final stage) => '스테이지 $stage',
    DailyLaunch(:final date) => dailyName(date),
    EndlessLaunch(:final difficulty) => '무한 모드 - ${difficulty.label}',
  };

  // ---- 끝내기 ----

  void _leave(NextAction action, {GameOutcome? outcome}) {
    if (_leaving || !mounted) return;
    _leaving = true;
    Navigator.of(context).pop(outcome ?? _c.outcome(action));
  }

  void _finishTutorial() {
    _leave(
      NextAction.next,
      outcome: GameOutcome(
        launch: launch,
        cleared: true,
        stars: 3,
        score: 0,
        seconds: _c.elapsedSeconds,
        fedMarmots: const {},
        nextAction: NextAction.next,
      ),
    );
  }

  /// 결과 점수 칸의 딱지: 첫 클리어이거나 지난 최고 점수를 넘었을 때.
  String? _badgeFor(int score) {
    final d = SaveService.instance.data;
    final l = launch;
    if (l is DailyLaunch) return d.daily.isDone(l.date) ? null : '오늘 성공!';
    final best = switch (l) {
      StageLaunch(:final stage) => d.stageBest[stage],
      EndlessLaunch(:final difficulty) => d.endlessBest[difficulty.name],
      TutorialLaunch() || DailyLaunch() => null,
    };
    if (best == null) return '첫 클리어!';
    return score > best ? '새 기록!' : null;
  }

  /// 굴 꾸미기 별을 알리는 말. 결과를 저장한 뒤에 부른다.
  String? _starNote(int bonus) {
    final l = launch;
    if (l is EndlessLaunch) {
      const max = BonusStars.endlessPerDay;
      if (bonus == 0) return '오늘 받을 굴 별 $max개를 다 모았어요';
      final n = SaveService.instance.data.bonus.endlessOn(SaveService.now());
      return '굴 꾸미기 별 $bonus개! (오늘 $n/$max)';
    }
    return bonus > 0 ? '오늘 도장 선물! 굴 꾸미기 별 $bonus개' : null;
  }

  Future<void> _onEnd(GameStatus status) async {
    if (!mounted) return;
    setState(() => _menuCell = null);
    if (_tutorial != null && status == GameStatus.cleared) return; // 튜토리얼은 대본이 마무리한다.
    final g = _c.game!;
    if (status == GameStatus.cleared && widget.timing.scale > 0) {
      final banner = Completer<void>();
      setState(() => _banner = banner);
      await banner.future;
      if (!mounted) return;
    } else {
      await Future<void>.delayed(widget.timing.ms(450));
    }
    if (!mounted) return;
    if (status == GameStatus.cleared) {
      final l = launch;
      final stamp = l is DailyLaunch && !SaveService.instance.data.daily.isDone(l.date);
      final hasNext = stamp || l is EndlessLaunch || (l is StageLaunch && l.stage < stageCount);
      final score = g.score(_c.elapsedSeconds);
      final outcome = _c.outcome(NextAction.next);
      final badge = _badgeFor(score.total);
      final bonus = SaveService.instance.bonusFor(l);
      final skill = SaveService.instance.skillFor(l, hinted: _c.hintUsed, revived: g.revivesUsed > 0);
      final goal = nextGoalAfter(SaveService.instance.data, l, stars: g.stars, fed: outcome.fedMarmots, bonus: bonus + skill.count);
      final streak = _streak == null || (l is StageLaunch && l.stage >= stageCount) ? null : _streak! + 1;
      await SaveService.instance.applyClearedEarly(outcome, skill: skill);
      if (!mounted) return;
      // 결과 창이 자리를 잡은 뒤 큰 글자의 그늘을 걷어, 그 사이 화면이 번쩍이지 않게 한다.
      Future<void>.delayed(widget.timing.ms(260), () {
        if (mounted) setState(() => _banner = null);
      });
      final step = SaveService.instance.lastFriendStep;
      final buddy = SaveService.instance.data.friends.buddy;
      final choice = await showResultPopup(
        context,
        stars: g.stars,
        score: score,
        badge: badge,
        seconds: _c.elapsedSeconds,
        parSeconds: g.parSeconds,
        hasNext: hasNext,
        nextLabel: switch (l) {
          DailyLaunch() => '도장 받기',
          EndlessLaunch() => '새 판',
          _ => '다음 판',
        },
        leaveLabel: _leaveLabel,
        goal: goal,
        streak: streak,
        nextStage: l is StageLaunch ? l.stage + 1 : 1,
        starNote: _starNote(bonus),
        skillNote: skill.note,
        friendStep: step,
        buddy: step?.found == buddy ? null : buddy, // 방금 온 친구는 아직 비밀
        missionsDone: [for (final m in SaveService.instance.lastMissions) m.text],
      );
      final friend = step?.found;
      if (friend != null && mounted) await showFriendArrival(context, friend);
      _leave(switch (choice) {
        ResultChoice.next => NextAction.next,
        ResultChoice.retry => NextAction.retry,
        ResultChoice.toMap => NextAction.toMap,
      });
    } else {
      AudioService.instance.playSfx(Sfx.lose);
      {
        final choice = await showFailPopup(
          context,
          canRevive: g.canRevive,
          left: {
            for (final w in const [1, 2, 3]) w: _c.remainingOf(w),
          },
          total: _c.spec.composition.count,
          streak: _streak ?? 0,
          leaveLabel: _leaveLabel,
        );
        if (!mounted) return;
        if (choice == FailChoice.revive) {
          _c.revive();
          return; // 이어 받은 판은 연출이 끝나면 onSettled가 저장한다.
        }
        _leave(choice == FailChoice.retry ? NextAction.retry : NextAction.toMap);
        return;
      }
    }
  }

  // ---- 일시정지 ----

  Future<void> _pause() async {
    if (_leaving || _c.paused || _c.status == GameStatus.cleared) return; // 깨는 연출 중에는 멈추지 않는다
    setState(() => _menuCell = null);
    _c.pauseClock();
    _saveBoard();
    while (true) {
      if (!mounted) return;
      final choice = await showPausePopup(
        context,
        tutorial: _tutorial != null,
        leaveLabel: _leaveLabel,
        streak: _c.started ? _streak ?? 0 : 0,
      );
      if (!mounted) return;
      switch (choice) {
        case PauseChoice.resume:
          _c.resumeClock();
          setState(() {}); // 설정(다 채운 숫자 흐리게)이 바뀌었을 수 있다.
          return;
        case PauseChoice.retry:
          await BoardSave.instance.remove(launch);
          _leave(NextAction.retry);
          return;
        case PauseChoice.toMap:
          _leave(NextAction.toMap);
          return;
        case PauseChoice.settings:
          await Navigator.of(context).push(fadeRoute<void>(const SettingsScreen(inGame: true)));
          continue;
      }
    }
  }

  // ---- 칸 조작 ----

  void _onTap(int cell) {
    if (_menuCell != null) {
      setState(() => _menuCell = null);
      return;
    }
    // 튜토리얼 설명 줄(또는 실패 안내)이 떠 있으면 판의 칸을 눌러도 다음으로 넘긴다.
    if (_tutorialTakesTap) {
      _tutorial!.tapAnywhere();
      return;
    }
    _c.tapCell(cell);
  }

  /// 힌트가 판 아래쪽 칸을 가리키면 안내 줄을 위에 띄운다.
  bool get _messageOnTop {
    final h = _c.hint;
    if (h == null) return false;
    final l = _c.layout;
    return l.topOf(h.cell) + l.cellHeight / 2 >= l.height / 2;
  }

  bool get _tutorialTakesTap {
    final t = _tutorial;
    return t != null && !t.finished && (t.failed || t.line.isExplain);
  }

  void _onLongPress(int cell) {
    if (_tutorialTakesTap) {
      _tutorial!.tapAnywhere();
      return;
    }
    if (!_c.canOpenMenu(cell)) return;
    // 메뉴가 떴다는 것을 손끝과 소리로도 알린다.
    HapticService.instance.light();
    AudioService.instance.playSfx(Sfx.button);
    setState(() => _menuCell = cell);
  }

  Rect? _localRectOf(int cell) {
    final g = _board.globalRectOf(cell);
    final box = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    if (g == null || box == null) return null;
    return Rect.fromPoints(box.globalToLocal(g.topLeft), box.globalToLocal(g.bottomRight));
  }

  @override
  Widget build(BuildContext context) {
    final tutorial = _tutorial;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _pause();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFC9D68B),
        body: DefaultTextStyle.merge(
          style: const TextStyle(fontFamily: 'Jua', color: Palette.outline),
          child: Stack(
            key: _stackKey,
            children: [
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    image: DecorationImage(image: AssetImage(GameArt.meadow), fit: BoxFit.cover),
                  ),
                ),
              ),
              // 튜토리얼: 판·버튼 밖 빈 곳을 눌러도 "다음"으로 넘긴다.
              if (tutorial != null)
                Positioned.fill(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: tutorial.tapAnywhere)),
              SafeArea(
                child: ListenableBuilder(
                  listenable: _c,
                  builder:
                      (context, _) => Column(
                        children: [
                          TopHud(controller: _c, keys: _hud, title: _title, onPause: _pause),
                          Expanded(
                            child: Stack(
                              children: [
                                Positioned.fill(
                                  child: Padding(
                                    padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
                                    child: Shaker(
                                      serial: _c.heartLostSerial,
                                      child: BoardView(
                                        controller: _c,
                                        handle: _board,
                                        onTap: _onTap,
                                        onLongPress: _onLongPress,
                                        onInteract: () {
                                          if (_menuCell != null) setState(() => _menuCell = null);
                                        },
                                      ),
                                    ),
                                  ),
                                ),
                                // 안내 한 줄은 자리를 따로 차지하지 않고 판 위에 잠깐 띄운다(판을 크게).
                                // 힌트가 아래쪽 칸을 가리키면 위쪽에 띄워 그 칸을 가리지 않는다.
                                if (tutorial == null)
                                  Positioned(
                                    left: 0,
                                    right: 0,
                                    height: 92, // 세 줄짜리 힌트까지
                                    top: _messageOnTop ? 0 : null,
                                    bottom: _messageOnTop ? null : 0,
                                    child: IgnorePointer(child: _MessageStrip(controller: _c)),
                                  ),
                              ],
                            ),
                          ),
                          if (tutorial != null)
                            SizedBox(
                              height: 128,
                              child: ListenableBuilder(
                                listenable: tutorial,
                                // 글이 길거나 글자가 크면 칸 안에 맞게 줄인다.
                                builder:
                                    (context, _) => LayoutBuilder(
                                      builder:
                                          (context, box) => FittedBox(
                                            fit: BoxFit.scaleDown,
                                            alignment: Alignment.bottomCenter,
                                            child: SizedBox(
                                              width: box.maxWidth,
                                              child: TutorialBubble(director: tutorial),
                                            ),
                                          ),
                                    ),
                              ),
                            ),
                          BottomHud(controller: _c, keys: _hud, hintStar: _hintStar),
                        ],
                      ),
                ),
              ),
              if (_menuCell != null)
                Positioned.fill(
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final cell = _menuCell!;
                      final r = _localRectOf(cell);
                      if (r == null) return const SizedBox();
                      return CookieMenu(
                        anchor: r,
                        area: box.biggest,
                        current: _c.cookiesAt(cell),
                        glow: _c.layout.isHex ? GameArt.hexGlow : GameArt.glowRing,
                        enabled: {
                          for (var n = 1; n <= 3; n++)
                            if (_c.canPlaceCount(n)) n,
                        },
                        onClose: () => setState(() => _menuCell = null),
                        onPick: (n) {
                          setState(() => _menuCell = null);
                          if (n != _c.cookiesAt(cell)) _c.setCookies(cell, n);
                        },
                      );
                    },
                  ),
                ),
              if (tutorial != null)
                Positioned.fill(
                  child: ListenableBuilder(
                    listenable: tutorial,
                    builder: (context, _) => TutorialPointer(director: tutorial, board: _board, hud: _hud),
                  ),
                ),
              Positioned.fill(
                child: ListenableBuilder(
                  listenable: _c,
                  builder: (context, _) => HurtFlash(serial: _c.heartLostSerial),
                ),
              ),
              if (_banner case final banner?)
                Positioned.fill(
                  child: ClearBanner(
                    perfect: _c.hearts == _c.maxHearts,
                    duration: widget.timing.ms(1650),
                    onDone: () {
                      if (!banner.isCompleted) banner.complete();
                    },
                  ),
                ),
              ListenableBuilder(
                listenable: _c,
                builder: (context, _) => _c.generating ? const _GeneratingCover() : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 판 아래 한 줄 안내: 힌트 말풍선, 거절 이유, 무한 모드 시작 안내.
class _MessageStrip extends StatefulWidget {
  const _MessageStrip({required this.controller});
  final GameController controller;

  @override
  State<_MessageStrip> createState() => _MessageStripState();
}

class _MessageStripState extends State<_MessageStrip> {
  int _seenToast = 0;
  String? _toast;
  Timer? _hide;

  @override
  void didUpdateWidget(covariant _MessageStrip oldWidget) {
    super.didUpdateWidget(oldWidget);
    _checkToast();
  }

  @override
  void initState() {
    super.initState();
    _seenToast = widget.controller.toastSerial;
  }

  void _checkToast() {
    final c = widget.controller;
    if (c.toastSerial != _seenToast) {
      _seenToast = c.toastSerial;
      _toast = c.toast;
      _hide?.cancel();
      _hide = Timer(const Duration(milliseconds: 2400), () {
        if (mounted) setState(() => _toast = null);
      });
    }
  }

  @override
  void dispose() {
    _hide?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _checkToast();
    final c = widget.controller;
    String? text;
    var pose = MarmotPose.idle;
    if (c.hint != null) {
      text = c.hint!.message;
      pose = MarmotPose.wave;
    } else if (_toast != null) {
      text = _toast;
    } else if (c.game == null && !c.generating) {
      text = '아무 칸이나 눌러 시작해요.\n처음 누른 칸 둘레에는 마멋이 없어요.';
      pose = MarmotPose.wave;
    } else if (c.launch case StageLaunch(:final stage) when stage <= 3 && !c.started) {
      // 처음 몇 판만: 어디서 시작하는지 알려 준다.
      text = '반짝이는 칸을 톡 눌러 시작해요!';
      pose = MarmotPose.wave;
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 180),
      child:
          text == null
              ? const SizedBox.expand(key: ValueKey('empty'))
              : Padding(
                key: ValueKey(text),
                padding: const EdgeInsets.fromLTRB(8, 0, 12, 0),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    MarmotSprite(pose: pose, height: 62),
                    const SizedBox(width: 4),
                    Expanded(
                      // 한 줄짜리 글에서도 말풍선 그림(9-조각)이 찌그러지지 않도록 최소 높이를 둔다.
                      child: SpeechBubble(
                        minHeight: 60,
                        leaves: false,
                        child: SizedBox(
                          width: double.infinity,
                          child: Text(
                            keepWords(text),
                            maxLines: 3,
                            overflow: TextOverflow.fade,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontFamily: 'Jua',
                              fontSize: 15,
                              height: 1.25,
                              color: Color(0xFF5E3E26),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
    );
  }
}

/// 무한 모드 "판을 고르는 중" 가림막.
class _GeneratingCover extends StatelessWidget {
  const _GeneratingCover();

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: ColoredBox(
        color: const Color(0x88000000),
        child: Center(
          child: WoodBox(
            radius: 26,
            rimWidth: 6,
            padding: const EdgeInsets.fromLTRB(26, 16, 26, 18),
            child: const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                MarmotSprite(pose: MarmotPose.hiding, height: 70),
                SizedBox(height: 8),
                Text('판을 고르는 중...', style: TextStyle(fontFamily: 'Jua', fontSize: 20, color: Wood.text)),
                SizedBox(height: 4),
                Text('찍지 않고 풀리는 판만 골라요', style: TextStyle(fontFamily: 'Jua', fontSize: 15, color: Wood.textSub)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
