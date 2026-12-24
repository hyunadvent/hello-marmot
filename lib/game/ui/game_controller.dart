import 'dart:async';
import 'dart:collection';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../services/audio_service.dart';
import '../../services/haptic_service.dart';
import '../engine/engine.dart';
import '../game_contract.dart';
import 'game_input.dart';

/// 도망 연출 하나(판 위를 달려 나가는 마멋).
class FleeFx {
  const FleeFx(this.id, this.cell, this.weight);
  final int id;
  final int cell;
  final int weight;
}

/// 판 위에 튀는 연출 신호. 판 그림([BoardView])이 받아 알갱이와 글자로 그린다.
sealed class BoardFx {
  const BoardFx();
}

/// 칸이 열려 풀잎과 흙이 튄다. [cells]는 열린 차례.
class DigFx extends BoardFx {
  const DigFx(this.cells);
  final List<int> cells;
}

/// 맞게 먹였다. [combo]는 틀리지 않고 이어 맞힌 수, [last]면 판의 마지막 마멋.
class FeedFx extends BoardFx {
  const FeedFx(this.cell, this.combo, {this.last = false, this.left = 0});
  final int cell;
  final int combo;
  final bool last;

  /// 아직 못 찾은 마멋 수.
  final int left;
}

/// 물결처럼 저절로 열리는 칸들.
class SweepFx extends BoardFx {
  const SweepFx(this.cells);
  final List<int> cells;
}

/// 다 찾은 마멋들이 만세를 부른다.
class CheerFx extends BoardFx {
  const CheerFx(this.cells);
  final List<int> cells;
}

/// 연출 속도. 테스트에서 0으로 줄일 수 있다.
class PlaybackTiming {
  const PlaybackTiming({this.scale = 1.0});
  final double scale;
  Duration ms(int v) => Duration(milliseconds: (v * scale).round());
  static const instant = PlaybackTiming(scale: 0);
}

/// 게임 화면의 두뇌. 엔진 [MarmotGame]을 감싸고, 엔진 이벤트를 차례로 재생하며
/// 화면에 보이는 판(보기 상태)을 조금씩 바꾼다. 화면은 이 객체만 보고 그린다.
class GameController extends ChangeNotifier {
  GameController({
    required this.launch,
    this.gate,
    this.timing = const PlaybackTiming(),
    MarmotGame? resume,
    int resumeSeconds = 0,
    this.gift = 0,
  })
    : spec = boardSpecFor(launch) {
    if (resume != null) {
      _game = resume;
      _baseSeconds = resumeSeconds;
      seconds.value = resumeSeconds;
    } else if (!spec.needsGeneration) {
      _game = createGame(launch);
    }
    _resetView();
  }

  final GameLaunch launch;
  final BoardSpec spec;
  final PlaybackTiming timing;

  /// 입력 허락 여부(튜토리얼이 끼운다). null이면 모두 허락.
  InputGate? gate;

  /// 입력이 막혔을 때(튜토리얼 안내 흔들기용).
  VoidCallback? onBlocked;

  /// 연출이 다 끝나고 판이 멈췄을 때마다 부른다.
  VoidCallback? onSettled;

  /// 첫 칸을 연 뒤 열어 줄 안전한 칸 수(연속 성공 선물).
  final int gift;

  /// 판 위에 튀는 연출 신호를 받을 곳(판 그림이 끼운다).
  void Function(BoardFx fx)? onFx;

  /// 틀리지 않고 이어 맞게 먹인 수와, 이 판에서 가장 길게 이은 수.
  int combo = 0;
  int bestCombo = 0;

  /// 숫자를 톡 눌러 살랑 흔든 횟수(칸 번호 → 번호). 바뀐 칸이 흔들린다.
  final Map<int, int> nudges = {};

  /// 판을 다 깨 마멋들이 함께 만세를 부르는 중.
  bool cheering = false;

  /// 판이 끝났을 때(클리어·실패). 연출이 끝난 뒤 한 번.
  void Function(GameStatus status)? onEnd;

  MarmotGame? _game;
  MarmotGame? get game => _game;

  int get cols => spec.cols;
  int get rows => spec.rows;
  int get cellCount => layout.length;

  /// 판의 모양(네모 · 육각형).
  late final BoardLayout layout = spec.layout;

  // ---- 보기 상태 (연출 중에는 엔진보다 조금 늦게 따라간다) ----
  late List<CellState> _vState;
  late Uint8List _vCookies;
  final LinkedHashMap<int, int> _vTimers = LinkedHashMap();
  int _vHearts = 3;
  final Set<int> _vFed = {};

  CellState stateAt(int cell) => _vState[cell];

  /// 숫자로 확정돼 마멋이 나와 쌀과자를 먹은 칸.
  bool isFedAt(int cell) => _vFed.contains(cell);
  int cookiesAt(int cell) => _vCookies[cell];
  int? timerAt(int cell) => _vTimers[cell];
  Map<int, int> get timers => Map.unmodifiable(_vTimers);
  bool get timerRunning => _vTimers.isNotEmpty;
  int get hearts => _vHearts;
  int get maxHearts => _game?.maxHearts ?? 3;

  /// 마멋 무게(드러난 칸에서만 의미가 있다).
  int weightAt(int cell) => _game?.puzzle.weights[cell] ?? 0;

  /// 연 칸의 숫자. 안개 숫자 칸은 값을 알려 주지 않는다(null, [fogAt]을 쓴다).
  int? numberAt(int cell) => fogAt(cell) == null && _vState[cell] == CellState.opened ? _game?.puzzle.sniff(cell) : null;

  /// 연 칸이 안개 숫자면 낮은 쪽 값(실제는 이 값이거나 1 크다).
  int? fogAt(int cell) => _vState[cell] == CellState.opened ? _game?.puzzle.fog[cell] : null;

  /// 짝꿍 판인지(마멋이 꼭 둘씩 붙어 있다).
  bool get pairs => _game?.puzzle.pairs ?? false;

  /// 둘 다 찾은(쌀과자를 먹은) 짝꿍들. 사이에 하트를 그린다.
  List<(int, int)> get fedPairs => [
    if (pairs)
      for (final a in _vFed)
        for (final b in layout.neighbors[a])
          if (a < b && _vFed.contains(b)) (a, b),
  ];

  /// 남은 무게(숫자 − 주변 쌀과자 − 주변 드러난 마멋 무게).
  int? remainingAt(int cell) {
    final low = fogAt(cell);
    final n = low ?? numberAt(cell);
    if (n == null) return null;
    var r = n;
    var hidden = false; // 아직 모르는 닫힌 칸이 남았는지
    for (final c in layout.neighbors[cell]) {
      final s = _vState[c];
      if (s == CellState.closed) {
        r -= _vCookies[c];
        if (!_vFed.contains(c)) hidden = true;
      } else if (s != CellState.opened) {
        r -= weightAt(c);
      }
    }
    // 안개 숫자는 화면만 보고도 다 찾았다고 알 수 있을 때만 0(높은 값까지 찾았거나 닫힌 칸이 없을 때).
    if (low != null) return r == -1 || !hidden ? 0 : null;
    return r;
  }

  /// 판에 나오는 그 무게(1 작은 · 2 중간 · 3 큰) 마멋 수.
  int totalOf(int weight) {
    final c = spec.composition;
    return switch (weight) {
      1 => c.small,
      2 => c.medium,
      3 => c.large,
      _ => 0,
    };
  }

  /// 이 판에서 놓을 수 있는 쌀과자 수인가(그 무게 마멋이 판에 있을 때만).
  /// 예: 작은 마멋만 나오는 판에서는 1개만 고를 수 있다.
  bool canPlaceCount(int n) => n >= 1 && n <= 3 && totalOf(n) > 0;

  /// 쌀과자 칸을 다시 눌렀을 때 다음 수: 고를 수 있는 다음 개수, 없으면 0(회수).
  int nextCookieCount(int current) {
    for (var n = current + 1; n <= 3; n++) {
      if (canPlaceCount(n)) return n;
    }
    return 0;
  }

  /// 아직 찾지 못한(닫힌 채 먹지 않은) 그 무게 마멋 수(보기 상태 기준).
  int remainingOf(int weight) {
    final g = _game;
    if (g == null) return totalOf(weight);
    var n = 0;
    for (var i = 0; i < cellCount; i++) {
      if (g.puzzle.weights[i] == weight && _vState[i] == CellState.closed && !_vFed.contains(i)) n++;
    }
    return n;
  }

  /// 쌀과자 주머니(보기 상태 기준).
  int get pouch {
    final g = _game;
    if (g == null) {
      final c = spec.composition;
      return c.totalWeight;
    }
    var hidden = 0, placed = 0;
    for (var i = 0; i < cellCount; i++) {
      if (_vState[i] == CellState.closed) {
        hidden += g.puzzle.weights[i];
        placed += _vCookies[i];
      }
    }
    return hidden - placed;
  }

  bool get started => _game?.started ?? false;
  int? get startCell => _game == null ? null : (_game!.started ? null : _game!.startCell);
  GameStatus get status => _game?.status ?? GameStatus.playing;

  /// 방금 연 칸들의 순서(물결처럼 열리는 연출용).
  final Map<int, int> revealOrder = {};

  /// 마지막 마멋 뒤 저절로 열리는 칸(뒤집히며 튀어 오르는 연출).
  final Set<int> sweeping = {};

  /// 먹는 중(진정 직후 잠들기 전) 칸.
  final Set<int> eating = {};

  /// 도망 연출들.
  final List<FleeFx> flees = [];
  int _fxId = 0;

  /// 하트를 잃은 순간(HUD 흔들기용) 번호.
  int heartLostSerial = 0;

  /// 마지막으로 하트를 잃은 칸(그 자리에서 하트가 떠오른다).
  int? heartLostCell;

  /// 연출 재생 중이면 입력을 받지 않는다. 한 수의 마지막에 마멋이 튀어나와 먹거나
  /// 도망가는 연출은 뒤에서 따로 돌므로([_playTail]) 여기에 들지 않는다.
  bool busy = false;

  /// 뒤에서 연출이 도는 중이라 화면이 엔진보다 늦은 칸.
  final Set<int> _held = {};

  /// 뒤에서 도는 연출이 아직 화면에서 깎지 않은 하트 수.
  int _heartsPending = 0;

  /// 뒤에서 도는 연출들. 판이 끝날 때는 모두 끝나기를 기다린다.
  final Set<Future<void>> _tails = {};

  /// 되돌리거나 처음부터 다시 하면 바뀐다(그 전에 시작한 뒤 연출을 버린다).
  int _tailRun = 0;

  /// 무한 모드 판을 고르는 중.
  bool generating = false;

  Hint? hint;

  /// 짧은 안내 글(거절 이유 등). 번호가 바뀌면 화면이 다시 띄운다.
  String? toast;
  int toastSerial = 0;

  // ---- 시간 ----
  final Stopwatch _clock = Stopwatch();

  /// 풀던 판을 이어서 할 때 앞서 쓴 시간.
  int _baseSeconds = 0;
  Timer? _ticker;
  bool _paused = false;
  bool _disposed = false;

  int get elapsedSeconds => _baseSeconds + _clock.elapsed.inSeconds;

  /// 화면에 보이는 경과 초. 판 전체를 다시 그리지 않도록 따로 알린다.
  final ValueNotifier<int> seconds = ValueNotifier(0);

  void _resetView() {
    final g = _game;
    _vState = List.filled(cellCount, CellState.closed);
    _vCookies = Uint8List(cellCount);
    _vTimers.clear();
    _vFed.clear();
    _vHearts = g?.hearts ?? 3;
    if (g != null) _syncFromGame();
  }

  void _syncFromGame() {
    final g = _game!;
    for (var i = 0; i < cellCount; i++) {
      if (_held.contains(i)) continue;
      _vState[i] = g.stateOf(i);
      _vCookies[i] = g.cookiesAt(i);
    }
    _vTimers
      ..removeWhere((c, _) => !_held.contains(c))
      ..addAll(g.activeTimers);
    _vFed
      ..clear()
      ..addAll(g.fedCells);
    _vHearts = g.hearts + _heartsPending;
  }

  /// 뒤에서 도는 연출을 모두 버린다.
  void _dropTails() {
    _tailRun++;
    _held.clear();
    _heartsPending = 0;
    eating.clear();
    flees.clear();
  }

  // ---- 입력 ----

  bool _allowed(GameInput input) {
    final g = gate;
    if (g == null || g(input)) return true;
    onBlocked?.call();
    return false;
  }

  bool get _canAct => !busy && !generating && !_disposed && status == GameStatus.playing && !_paused;

  int? _lastTapCell;
  DateTime _lastTapAt = DateTime.fromMillisecondsSinceEpoch(0);

  /// 칸 탭.
  void tapCell(int cell) {
    if (!_canAct) return;
    final now = DateTime.now();
    final doubleTap = _lastTapCell == cell && now.difference(_lastTapAt) < const Duration(milliseconds: 380);
    _lastTapCell = cell;
    _lastTapAt = now;

    if (_game == null) {
      if (_allowed(OpenInput(cell))) _generateAndOpen(cell);
      return;
    }
    final s = _vState[cell];
    if (s == CellState.closed) {
      final c = _vCookies[cell];
      if (c > 0) {
        // 놓는 순간 판정이라 쌀과자가 있는 칸은 이미 먹은 칸이다(바꿀 수 없음).
        if (_vFed.contains(cell)) _toast(_rejectText(RejectReason.alreadyFed));
        return;
      } else {
        if (!_allowed(OpenInput(cell))) return;
        _lastTapCell = null; // 여는 탭은 두 번 탭의 첫 번째로 치지 않는다
        final fresh = !_game!.started;
        final events = _game!.open(cell);
        _run([...events, if (fresh && gift > 0) ..._game!.openGift(gift)]);
      }
    } else if (s == CellState.opened) {
      if ((numberAt(cell) ?? fogAt(cell) ?? 0) == 0) return;
      if (!doubleTap) {
        _peekAround(cell);
        return;
      }
      _lastTapCell = null;
      if (!_allowed(ChordInput(cell))) return;
      _run(_game!.chord(cell));
    }
  }

  /// 숫자 칸을 톡: 그 숫자가 세는 닫힌 칸들이 살랑 흔들려 어디를 보는지 알려 준다.
  void _peekAround(int cell) {
    nudges[cell] = (nudges[cell] ?? 0) + 1;
    for (final n in layout.neighbors[cell]) {
      if (_vState[n] == CellState.closed && !_vFed.contains(n)) nudges[n] = (nudges[n] ?? 0) + 1;
    }
    AudioService.instance.playSfx(Sfx.peek);
    HapticService.instance.tick();
    notifyListeners();
  }

  void _missed() => combo = 0;

  /// 길게 누르기: 쌀과자 메뉴를 열어도 되면 true.
  bool canOpenMenu(int cell) {
    if (!_canAct || _game == null) return false;
    if (_vState[cell] != CellState.closed || _vFed.contains(cell) || _held.contains(cell)) return false;
    if (!started) {
      _toast(_rejectText(RejectReason.mustOpenStart));
      return false;
    }
    return _allowed(MenuInput(cell));
  }

  void setCookies(int cell, int to) {
    if (!_canAct || _game == null) return;
    if (!_allowed(CookiesInput(cell, to))) return;
    _run(_game!.setCookies(cell, to));
  }

  void pass() {
    if (!_canAct || _game == null) return;
    if (!_allowed(const PassInput())) return;
    _run(_game!.pass());
  }

  bool get canUndo => !busy && (_game?.canUndo ?? false);
  bool get undoUsed => _game?.undoUsed ?? false;
  bool get canPass => !busy && (_game?.canPass ?? false);

  void undo() {
    if (!_canAct || _game == null) return;
    if (!_allowed(const UndoInput())) return;
    _run(_game!.undo());
  }

  void requestHint() {
    if (!_canAct) return;
    if (!_allowed(const HintInput())) return;
    if (_game == null) {
      _toast('아무 칸이나 눌러 시작해요. 그 칸 주변에는 마멋이 없어요.');
      return;
    }
    final h = _game!.hint();
    hint = h;
    if (h == null) _toast('지금은 확실한 칸이 안 보여요.');
    notifyListeners();
  }

  void clearHint() {
    if (hint == null) return;
    hint = null;
    notifyListeners();
  }

  /// 실패한 판을 하트 1개로 이어 하기(판마다 한 번).
  void revive() {
    final g = _game;
    if (g == null || !g.canRevive) return;
    _run(g.revive());
  }

  /// 같은 판을 처음부터(튜토리얼 다시 하기).
  void restart() {
    _game = spec.needsGeneration ? null : createGame(launch);
    busy = false;
    hint = null;
    combo = bestCombo = 0;
    cheering = false;
    _dropTails();
    revealOrder.clear();
    sweeping.clear();
    _clock
      ..stop()
      ..reset();
    _baseSeconds = 0;
    seconds.value = 0;
    _resetView();
    AudioService.instance.setBgmFast(false);
    notifyListeners();
  }

  void pauseClock() {
    _paused = true;
    _clock.stop();
  }

  void resumeClock() {
    _paused = false;
    _updateClock();
  }

  bool get paused => _paused;

  void _updateClock() {
    final run = started && status == GameStatus.playing && !_paused && !_disposed;
    if (run && !_clock.isRunning) {
      _clock.start();
      _ticker ??= Timer.periodic(const Duration(milliseconds: 250), (_) {
        if (!_disposed) seconds.value = elapsedSeconds;
      });
    } else if (!run && _clock.isRunning) {
      _clock.stop();
    }
  }

  // ---- 무한 모드 판 만들기 ----

  Future<void> _generateAndOpen(int cell) async {
    final d = (launch as EndlessLaunch).difficulty;
    generating = true;
    notifyListeners();
    // "판을 고르는 중"이 먼저 그려지게 한 박자 쉰다(웹에서는 compute가 같은 스레드에서 돈다).
    await Future<void>.delayed(const Duration(milliseconds: 60));
    final req = endlessRequest(d, startCol: cell % cols, startRow: cell ~/ cols, seed: Random().nextInt(1 << 30));
    Puzzle puzzle;
    try {
      puzzle = await compute(generateEndlessPuzzle, req);
    } catch (_) {
      puzzle = generateEndlessPuzzle(req);
    }
    if (_disposed) return;
    _game = MarmotGame(puzzle);
    _resetView();
    generating = false;
    _run(_game!.open(cell));
  }

  // ---- 이벤트 재생 ----

  void _run(List<GameEvent> events) {
    if (events.length == 1 && events.first is ActionRejected) {
      final r = (events.first as ActionRejected).reason;
      final text = _rejectText(r);
      if (text != null) _toast(text);
      return;
    }
    hint = null;
    _play(events);
  }

  /// 화면이 띄우는 짧은 안내.
  void showToast(String text) => _toast(text);

  void _toast(String? text) {
    if (text == null) return;
    toast = text;
    toastSerial++;
    notifyListeners();
  }

  Future<void> _wait(int ms) async {
    final d = timing.ms(ms);
    if (d > Duration.zero) await Future<void>.delayed(d);
  }

  Future<void> _play(List<GameEvent> events) async {
    busy = true;
    _updateClock();
    notifyListeners();
    final audio = AudioService.instance;
    final haptic = HapticService.instance;
    GameStatus? ended;
    final sweepNext = events.any((e) => e is RestOpened);
    var lastMarmot = -1;
    // 튜토리얼은 연출이 끝난 뒤 말이 이어져야 하므로 끝까지 기다린다.
    final free = gate == null && timing.scale > 0;
    final tail = free ? _tailStart(events) : events.length;
    for (final e in events.take(tail)) {
      if (_disposed) return;
      switch (e) {
        case CellsOpened(:final cells):
          revealOrder.clear();
          for (var i = 0; i < cells.length; i++) {
            revealOrder[cells[i]] = i;
            _vState[cells[i]] = CellState.opened;
          }
          audio.playSfx(cells.length < 4 ? Sfx.reveal : Sfx.revealMany);
          haptic.open(cells.length);
          onFx?.call(DigFx(cells));
          notifyListeners();
          if (!free || !identical(e, events.last)) await _wait(min(90 + cells.length * 14, 420));
        case RestOpened(:final cells):
          await _sweepRest(cells, lastMarmot);
        case GiftOpened(:final cells):
          await _wait(260);
          _toast('연속 성공 선물! 안전한 칸 ${cells.length}개를 열었어요.');
          for (final c in cells) {
            if (_disposed) return;
            revealOrder.clear();
            sweeping.add(c);
            _vState[c] = CellState.opened;
            audio.playSfx(Sfx.star);
            onFx?.call(SweepFx([c]));
            haptic.light();
            notifyListeners();
            await _wait(300);
          }
        case CookiesChanged(:final cell, :final from, :final to):
          _vCookies[cell] = to;
          audio.playSfx(to > from ? Sfx.place : Sfx.pickup);
          notifyListeners();
          await _wait(60);
        case CookiesReturned() || MarmotWoke():
          await _marmotStep(e);
        case TimerTicked(:final cell, :final turnsLeft):
          _vTimers[cell] = turnsLeft;
          notifyListeners();
          await _wait(280);
        case MarmotCalmed(:final cell):
          _vTimers.remove(cell);
          _vState[cell] = CellState.calmed;
          eating.add(cell);
          audio.playSfx(Sfx.eat);
          notifyListeners();
          await _wait(900);
          eating.remove(cell);
          audio.playSfx(Sfx.calm);
          notifyListeners();
          await _wait(250);
        case MarmotFed(:final fed):
          lastMarmot = fed.last.$1;
          await _marmotStep(e, eatMs: sweepNext ? 620 : 900); // 마지막 마멋이면 곧바로 촤르르
        case EmptyGuessed(:final cell, :final heartsLeft):
          _missed();
          haptic.heavy();
          heartLostCell = cell;
          _vHearts = heartsLeft + _heartsPending;
          heartLostSerial++;
          audio.playSfx(Sfx.heartLose);
          _toast('여기엔 마멋이 없어요! 하트가 하나 줄었어요.');
          notifyListeners();
          await _wait(420);
        case MarmotFled(:final cell):
          lastMarmot = cell;
          _heartsPending++;
          await _marmotStep(e);
        case GameCleared():
          ended = GameStatus.cleared;
        case GameFailed():
          ended = GameStatus.failed;
        case UndoApplied():
          _missed();
          _dropTails();
          _syncFromGame();
          audio.playSfx(Sfx.pickup);
        case Revived():
          _syncFromGame();
          audio.playSfx(Sfx.star);
        case ActionRejected():
          break;
      }
    }
    if (_disposed) return;
    if (tail < events.length) _startTail(events.sublist(tail));
    // 앞 수의 마멋이 아직 달아나는 중이면 결과 화면은 그 뒤에 띄운다.
    if (ended != null) await Future.wait(_tails.toList());
    if (_disposed) return;
    if (ended == GameStatus.cleared) await _cheer();
    if (_disposed) return;
    _syncFromGame();
    busy = false;
    audio.setBgmFast(_vTimers.isNotEmpty);
    _updateClock();
    notifyListeners();
    onSettled?.call();
    if (ended != null) {
      audio.setBgmFast(false);
      onEnd?.call(ended);
    }
  }

  /// 다 찾았다! 먹은 마멋들이 함께 만세를 부르며 색종이를 뿌린다.
  Future<void> _cheer() async {
    if (gate != null || timing.scale == 0 || _vFed.isEmpty) return;
    cheering = true;
    onFx?.call(CheerFx(_vFed.toList()));
    AudioService.instance.playSfx(Sfx.finale);
    HapticService.instance.finale();
    notifyListeners();
    await _wait(800);
  }

  /// 여기부터 끝까지가 마멋 한 마리의 마무리 연출뿐이라 뒤에서 돌려도 되는 자리.
  int _tailStart(List<GameEvent> events) {
    var i = events.length;
    while (i > 0) {
      final e = events[i - 1];
      final ok = e is MarmotFed || e is MarmotFled || e is CookiesReturned || (e is MarmotWoke && e.turnsLeft <= 0);
      if (!ok) break;
      i--;
    }
    return i;
  }

  void _startTail(List<GameEvent> events) {
    for (final e in events) {
      switch (e) {
        case CookiesReturned(:final cells):
          _held.addAll(cells);
        case MarmotWoke(:final cell):
          _held.add(cell);
        case MarmotFled(:final cell):
          _held.add(cell);
          _heartsPending++;
        default:
          break;
      }
    }
    late final Future<void> run;
    run = _playTail(events).whenComplete(() => _tails.remove(run));
    _tails.add(run);
  }

  /// 입력을 막지 않고 뒤에서 도는 마무리 연출.
  Future<void> _playTail(List<GameEvent> events) async {
    final run = _tailRun;
    for (final e in events) {
      await _marmotStep(e);
      if (_disposed || run != _tailRun) return;
    }
    AudioService.instance.setBgmFast(_vTimers.isNotEmpty);
  }

  /// 마멋이 깨고, 먹고, 달아나는 연출 한 토막. 기다리는 사이 판이 되돌려졌으면 멈춘다.
  Future<void> _marmotStep(GameEvent e, {int eatMs = 900}) async {
    final run = _tailRun;
    bool gone() => _disposed || run != _tailRun;
    final audio = AudioService.instance;
    final haptic = HapticService.instance;
    switch (e) {
      case CookiesReturned(:final cells):
        for (final c in cells) {
          _vCookies[c] = 0;
        }
        audio.playSfx(Sfx.pickup);
        notifyListeners();
        await _wait(220);
      case MarmotWoke(:final cell, :final turnsLeft):
        _vCookies[cell] = 0;
        _vState[cell] = CellState.awake;
        _vTimers[cell] = turnsLeft;
        audio.playSfx(Sfx.alarm);
        haptic.light();
        audio.setBgmFast(true);
        notifyListeners();
        await _wait(650);
      case MarmotFed(:final fed):
        for (final (c, _) in fed) {
          _vFed.add(c);
          eating.add(c);
          combo++;
          bestCombo = max(bestCombo, combo);
          final left = remainingOf(1) + remainingOf(2) + remainingOf(3);
          onFx?.call(FeedFx(c, combo, last: left == 0, left: left));
        }
        audio.playSfx(Sfx.eat);
        audio.playSfx(Sfx.combo(combo));
        haptic.feed(combo);
        notifyListeners();
        await _wait(eatMs);
        if (gone()) return;
        for (final (c, _) in fed) {
          eating.remove(c);
        }
        notifyListeners();
        await _wait(120);
      case MarmotFled(:final cell, :final weight):
        _vTimers.remove(cell);
        _vState[cell] = CellState.fled;
        _held.remove(cell);
        _missed();
        audio.playSfx(Sfx.flee);
        haptic.heavy();
        if (timing.scale > 0) {
          final fx = FleeFx(_fxId++, cell, weight);
          flees.add(fx);
          Future<void>.delayed(timing.ms(1100), () {
            flees.remove(fx);
            if (!_disposed) notifyListeners();
          });
        }
        notifyListeners();
        await _wait(520);
        if (gone()) return;
        _heartsPending--;
        _vHearts--;
        heartLostCell = cell;
        heartLostSerial++;
        audio.playSfx(Sfx.heartLose);
        notifyListeners();
        await _wait(380);
      default:
        break;
    }
  }

  /// 남은 빈 칸을 [from](마지막 마멋)에서 가까운 칸부터 물결처럼 연다.
  Future<void> _sweepRest(List<int> cells, int from) async {
    final origin = from < 0 ? cellCount ~/ 2 : from;
    final waves = SplayTreeMap<int, List<int>>();
    for (final c in cells) {
      (waves[layout.distance(c, origin).round()] ??= []).add(c);
    }
    final step = (900 ~/ waves.length).clamp(55, 110);
    final haptic = HapticService.instance;
    revealOrder.clear();
    AudioService.instance.playSfx(cells.length < 4 ? Sfx.reveal : Sfx.sweep);
    haptic.sweep(waves.length, step);
    var left = waves.length;
    for (final wave in waves.values) {
      for (final c in wave) {
        sweeping.add(c);
        _vState[c] = CellState.opened;
      }
      onFx?.call(SweepFx(wave));
      haptic.sweepTick(last: --left == 0);
      notifyListeners();
      await _wait(step);
      if (_disposed) return;
    }
    await _wait(450);
  }

  String? _rejectText(RejectReason r) => switch (r) {
    RejectReason.mustOpenStart => spec.needsGeneration ? null : '반짝이는 시작 칸부터 열어요.',
    RejectReason.hasCookies => '쌀과자가 놓인 칸은 열 수 없어요.',
    RejectReason.chordMismatch => '주변 쌀과자 수가 숫자와 달라요.',
    RejectReason.nothingToOpen => '더 열 칸이 없어요.',
    RejectReason.undoUsed => '실행 취소는 판마다 한 번이에요.',
    RejectReason.undoUnavailable => '되돌릴 수 있는 동작이 없어요.',
    RejectReason.undoDuringTimer => '깜짝 타이머가 도는 동안에는 되돌릴 수 없어요.',
    RejectReason.noTimer => null,
    RejectReason.alreadyFed => '이 마멋은 벌써 쌀과자를 먹었어요.',
    RejectReason.notPlaying ||
    RejectReason.notClosed ||
    RejectReason.sameCookies ||
    RejectReason.badCookieCount ||
    RejectReason.notNumber ||
    RejectReason.reviveUnavailable => null,
  };

  /// 결과 화면에 넘길 값.
  GameOutcome outcome(NextAction action) {
    final g = _game;
    final secs = elapsedSeconds;
    return GameOutcome(
      launch: launch,
      cleared: g?.isCleared ?? false,
      stars: g?.stars ?? 0,
      score: g == null ? 0 : g.score(secs).total,
      seconds: secs,
      fedMarmots: g?.fedMarmots ?? const {1: 0, 2: 0, 3: 0},
      nextAction: action,
      bestCombo: bestCombo,
      beatPar: (g?.isCleared ?? false) && g!.parSeconds > 0 && secs <= g.parSeconds,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _ticker?.cancel();
    _clock.stop();
    seconds.dispose();
    super.dispose();
  }
}
