/// 헬로우 마멋 게임 상태 기계. 순수 Dart.
///
/// 규칙 결정과 이유는 `docs/rules.md`. 모든 동작은 연출용 [GameEvent] 목록을 돌려준다.
library;

import 'dart:collection';
import 'dart:math';
import 'dart:typed_data';

import 'board.dart';
import 'events.dart';
import 'hint.dart';
import 'solver.dart';

/// 칸이 지금 어떤 모습인지.
enum CellState {
  /// 닫힌 풀 칸(쌀과자가 놓였을 수 있음).
  closed,

  /// 열린 빈 칸(킁킁 숫자 표시).
  opened,

  /// 깨어난 마멋(깜짝 타이머 진행 중).
  awake,

  /// 진정되어 다시 잠든 마멋(해결됨, 쌀과자를 먹었음).
  calmed,

  /// 도망간 마멋(빈 우리).
  fled,
}

enum GameStatus { playing, cleared, failed }

/// 점수 내역. 수치는 기획서 "승패 조건과 점수" 표.
class ScoreBreakdown {
  const ScoreBreakdown({
    required this.fedPoints,
    required this.calmPenalty,
    required this.fleePenalty,
    required this.heartBonus,
    required this.timeBonus,
  });

  /// 정확히 먹인 마멋 무게 × 100.
  final int fedPoints;

  /// 진정 성공 횟수 × −50 (음수).
  final int calmPenalty;

  /// 도망 횟수 × −200 (음수).
  final int fleePenalty;

  /// 클리어 시 남은 하트 × 300.
  final int heartBonus;

  /// 클리어 시 기준 시간보다 빠른 초 × 5.
  final int timeBonus;

  /// 합계(0 아래로는 내려가지 않음).
  int get total {
    final t = fedPoints + calmPenalty + fleePenalty + heartBonus + timeBonus;
    return t < 0 ? 0 : t;
  }
}

class _Snapshot {
  _Snapshot(MarmotGame g)
    : states = List.of(g._state),
      cookies = Uint8List.fromList(g._cookies),
      hearts = g._hearts,
      started = g._started,
      turns = g._turns,
      calms = g._calms,
      flees = g._flees,
      fed = Set.of(g._fed);
  final Set<int> fed;
  final List<CellState> states;
  final Uint8List cookies;
  final int hearts;
  final bool started;
  final int turns;
  final int calms;
  final int flees;
}

/// 게임 한 판.
class MarmotGame {
  MarmotGame(
    this.puzzle, {
    this.maxHearts = 3,
    this.requireStartFirst = true,
    this.timerTurns = defaultTimerTurns,
    this.revealFed = true,
    this.instantJudge = true,
  }) : _state = List.filled(puzzle.layout.length, CellState.closed),
       _cookies = Uint8List(puzzle.layout.length),
       _hearts = maxHearts;

  /// 깜짝 타이머 기본 턴 수. 0 = 타이머 없음: 마멋을 깨우면(잘못 열거나 쌀과자 수가 틀리면) 바로 도망간다.
  /// 1 이상이면 그만큼 턴을 준 뒤 둘레를 판정한다(테스트·이전 규칙용).
  static const int defaultTimerTurns = 0;
  static const int pointsPerWeight = 100;
  static const int calmPoints = -50;
  static const int fleePoints = -200;
  static const int heartPoints = 300;
  static const int secondPoints = 5;

  final Puzzle puzzle;
  final int maxHearts;

  /// 참이면 첫 동작은 시작 칸 열기만 받는다(스테이지·튜토리얼·무한 모두 기본).
  final bool requireStartFirst;

  /// 깜짝 타이머 턴 수.
  final int timerTurns;

  /// 참이면 숫자로 확정된 칸에 쌀과자가 정확히 놓였을 때 마멋이 나와 먹는다([MarmotFed]).
  final bool revealFed;

  /// 참이면 쌀과자를 놓는 순간 판정한다(기본, rules.md "놓는 순간 판정").
  /// 맞는 수 → 마멋이 나와 먹고 칸이 고정, 틀린 수 → 그 마멋이 바로 도망(하트 −1),
  /// 빈 칸 → 하트 −1 · 쌀과자를 돌려받고 칸이 열린다. 놓은 뒤 개수를 바꾸거나 회수할 수 없다.
  /// 거짓이면 예전처럼 마지막에 몰아 판정한다(테스트·이전 규칙용).
  final bool instantJudge;

  final List<CellState> _state;
  final Uint8List _cookies;

  /// 깨어난 마멋 칸 → 남은 턴. 깨어난 순서를 지킨다.
  final LinkedHashMap<int, int> _timers = LinkedHashMap();

  /// 숫자로 확정된 칸에 쌀과자가 정확히 놓여 마멋이 나와 먹은 칸(닫힌 칸, 더는 못 바꿈).
  final Set<int> _fed = {};

  int _hearts;
  bool _started = false;
  int _turns = 0;
  int _calms = 0;
  int _flees = 0;
  bool _undoUsed = false;
  _Snapshot? _undo;
  int _revives = 0;
  int _hints = 0;
  GameStatus _status = GameStatus.playing;

  /// 판당 무료 이어 하기 횟수.
  static const int maxRevives = 1;

  // ---- 읽기 ----

  BoardLayout get layout => puzzle.layout;
  int get cols => puzzle.cols;
  int get rows => puzzle.rows;
  int get cellCount => layout.length;
  GameStatus get status => _status;
  bool get isPlaying => _status == GameStatus.playing;
  bool get isCleared => _status == GameStatus.cleared;
  bool get isFailed => _status == GameStatus.failed;
  bool get started => _started;
  int get hearts => _hearts;
  int get turns => _turns;

  /// 마멋이 나와 쌀과자를 먹은 칸인지(숫자로 확정 + 쌀과자 수가 무게와 같음).
  bool isFed(int cell) => _fed.contains(cell);
  Set<int> get fedCells => Set.unmodifiable(_fed);
  int get calmCount => _calms;
  int get fleeCount => _flees;
  int get hintsUsed => _hints;
  int get revivesUsed => _revives;
  bool get undoUsed => _undoUsed;
  int get startCell => puzzle.start;
  int get parSeconds => puzzle.parSeconds;

  CellState stateOf(int cell) => _state[cell];
  int cookiesAt(int cell) => _cookies[cell];

  /// 열린 칸의 킁킁 숫자(열리지 않았으면 null).
  int? numberAt(int cell) =>
      _state[cell] == CellState.opened && !puzzle.fog.containsKey(cell) ? puzzle.sniff(cell) : null;

  /// 연 칸이 안개 숫자면 낮은 쪽 값(실제 값은 이 값이거나 1 크다), 아니면 null.
  int? fogAt(int cell) => _state[cell] == CellState.opened ? puzzle.fog[cell] : null;

  /// 연 칸에 보이는 글("3" 또는 안개 숫자 "2~3").
  String? numberTextAt(int cell) {
    final low = fogAt(cell);
    return low == null ? numberAt(cell)?.toString() : '$low~${low + 1}';
  }

  /// 드러난 마멋(깨어남·진정·도망)의 무게, 아니면 null.
  int? revealedWeightAt(int cell) {
    final s = _state[cell];
    if (s == CellState.awake || s == CellState.calmed || s == CellState.fled) return puzzle.weights[cell];
    return null;
  }

  /// 깨어난 마멋의 남은 턴(없으면 null).
  int? timerAt(int cell) => _timers[cell];

  /// 깨어난 순서대로 (칸, 남은 턴).
  Map<int, int> get activeTimers => Map.unmodifiable(_timers);
  bool get hasActiveTimer => _timers.isNotEmpty;

  /// 쌀과자 주머니: 아직 숨은 마멋 무게 합 − 닫힌 칸에 놓인 쌀과자 수. 음수가 될 수 있다.
  int get pouch {
    var hidden = 0, placed = 0;
    for (var i = 0; i < cellCount; i++) {
      if (_state[i] == CellState.closed) {
        hidden += puzzle.weights[i];
        placed += _cookies[i];
      }
    }
    return hidden - placed;
  }

  /// 판 전체 마멋 무게(시작 시 주머니 값).
  int get totalWeight => puzzle.totalWeight;

  /// "남은 무게 옅게 보기": 숫자 − 주변 닫힌 칸 쌀과자 − 주변 드러난 마멋 무게. 열린 칸만.
  int? remainingAt(int cell) {
    final n = numberAt(cell);
    if (n == null) return null;
    var r = n;
    for (final c in layout.neighbors[cell]) {
      if (_state[c] == CellState.closed) {
        r -= _cookies[c];
      } else {
        r -= revealedWeightAt(c) ?? 0;
      }
    }
    return r;
  }

  /// 닫힌 빈 칸이 하나도 없는지(마지막 빈 칸까지 열었는지).
  bool get allEmptyOpened {
    for (var i = 0; i < cellCount; i++) {
      if (_state[i] == CellState.closed && puzzle.weights[i] == 0) return false;
    }
    return true;
  }

  bool get _hasClosedCell => _state.contains(CellState.closed);

  /// 기다리기([pass])를 할 수 있는지(타이머가 돌 때만). 화면은 이때 "기다리기" 버튼을 보인다.
  bool get canPass => _status == GameStatus.playing && _timers.isNotEmpty;

  bool get canUndo => _status == GameStatus.playing && !_undoUsed && _undo != null && _timers.isEmpty;
  bool get canRevive => _status == GameStatus.failed && _revives < maxRevives;

  /// 클리어 시 별(남은 하트 수), 아니면 0.
  int get stars => _status == GameStatus.cleared ? _hearts.clamp(1, 3) : 0;

  /// 무게 → 정확히 먹인(닫힌 채 쌀과자 양이 맞는) 마멋 수. 진정된 마멋은 넣지 않는다.
  Map<int, int> get fedMarmots {
    final out = {1: 0, 2: 0, 3: 0};
    for (var i = 0; i < cellCount; i++) {
      final w = puzzle.weights[i];
      if (w > 0 && _state[i] == CellState.closed && _cookies[i] == w) out[w] = out[w]! + 1;
    }
    return out;
  }

  /// 점수. 경과 시간(초)은 화면이 잰 값을 넘긴다.
  ScoreBreakdown score(int elapsedSeconds) {
    var fed = 0;
    fedMarmots.forEach((w, n) => fed += w * n * pointsPerWeight);
    final cleared = _status == GameStatus.cleared;
    final par = puzzle.parSeconds;
    final faster = par - elapsedSeconds;
    return ScoreBreakdown(
      fedPoints: fed,
      calmPenalty: _calms * calmPoints,
      fleePenalty: _flees * fleePoints,
      heartBonus: cleared ? _hearts * heartPoints : 0,
      timeBonus: cleared && faster > 0 ? faster * secondPoints : 0,
    );
  }

  // ---- 동작 ----

  /// 칸 열기(탭). 빈 칸이면 열고(0이면 연쇄), 마멋이면 깨운다. 1턴.
  List<GameEvent> open(int cell) {
    final r = _check(cell, needStart: true);
    if (r != null) return [ActionRejected(r)];
    if (_state[cell] != CellState.closed) return const [ActionRejected(RejectReason.notClosed)];
    if (_cookies[cell] > 0) return const [ActionRejected(RejectReason.hasCookies)];
    return _act((ev, woken) {
      _started = true;
      _openCells([cell], ev, woken);
    });
  }

  /// 쌀과자 수를 정한다(0 = 회수). 1턴.
  List<GameEvent> setCookies(int cell, int count) {
    final r = _check(cell);
    if (r != null) return [ActionRejected(r)];
    if (count < 0 || count > 3) return const [ActionRejected(RejectReason.badCookieCount)];
    if (_state[cell] != CellState.closed) return const [ActionRejected(RejectReason.notClosed)];
    if (_fed.contains(cell)) return const [ActionRejected(RejectReason.alreadyFed)];
    if (_cookies[cell] == count) return const [ActionRejected(RejectReason.sameCookies)];
    if (instantJudge) {
      // 놓는 순간 판정: 개수는 한 번에 고르고, 놓은 뒤에는 바꾸거나 회수하지 않는다.
      if (count == 0 || _cookies[cell] > 0) return const [ActionRejected(RejectReason.alreadyFed)];
      return _act((ev, woken) {
        _cookies[cell] = count;
        ev.add(CookiesChanged(cell, 0, count));
        final w = puzzle.weights[cell];
        if (w == count) {
          _fed.add(cell);
          ev.add(MarmotFed([(cell, w)]));
        } else if (w > 0) {
          _wake(cell, WakeCause.wrongCookies, ev, woken);
        } else {
          _cookies[cell] = 0;
          ev.add(CookiesReturned([cell]));
          _flees++;
          if (_hearts > 0) _hearts--;
          ev.add(EmptyGuessed(cell, _hearts));
          _openCells([cell], ev, woken);
        }
      });
    }
    return _act((ev, woken) {
      final from = _cookies[cell];
      _cookies[cell] = count;
      ev.add(CookiesChanged(cell, from, count));
    });
  }

  /// 쌀과자 칸 탭: 0→1→2→3→회수 순으로 바꾼다. 1턴.
  List<GameEvent> cycleCookies(int cell) {
    if (cell < 0 || cell >= cellCount) return const [ActionRejected(RejectReason.notClosed)];
    return setCookies(cell, (_cookies[cell] + 1) % 4);
  }

  /// 숫자 칸 코드 열기(두 번 탭). 주변 쌀과자·드러난 마멋 무게 합이 숫자와 같으면
  /// 쌀과자 없는 닫힌 이웃을 한 번에 연다(마멋이 있으면 깨어남). 1턴.
  List<GameEvent> chord(int cell) {
    final r = _check(cell);
    if (r != null) return [ActionRejected(r)];
    if (_state[cell] != CellState.opened) return const [ActionRejected(RejectReason.notNumber)];
    if (remainingAt(cell) != 0) return const [ActionRejected(RejectReason.chordMismatch)];
    final targets = [
      for (final n in layout.neighbors[cell])
        if (_state[n] == CellState.closed && _cookies[n] == 0) n,
    ];
    if (targets.isEmpty) return const [ActionRejected(RejectReason.nothingToOpen)];
    return _act((ev, woken) => _openCells(targets, ev, woken));
  }

  /// 기다리기: 깜짝 타이머가 도는 동안 아무것도 바꾸지 않고 1턴을 보낸다.
  /// (이웃을 이미 다 먹였는데 열 칸이 없을 때를 위한 동작. rules.md 참고)
  List<GameEvent> pass() {
    if (_status != GameStatus.playing) return const [ActionRejected(RejectReason.notPlaying)];
    if (_timers.isEmpty) return const [ActionRejected(RejectReason.noTimer)];
    return _act((ev, woken) {});
  }

  /// 실행 취소(판당 1회, 깜짝 타이머가 돌거나 타이머가 얽힌 동작 뒤에는 불가). 턴을 쓰지 않는다.
  List<GameEvent> undo() {
    if (_status != GameStatus.playing) return const [ActionRejected(RejectReason.notPlaying)];
    if (_undoUsed) return const [ActionRejected(RejectReason.undoUsed)];
    if (_timers.isNotEmpty) return const [ActionRejected(RejectReason.undoDuringTimer)];
    final s = _undo;
    if (s == null) return const [ActionRejected(RejectReason.undoUnavailable)];
    for (var i = 0; i < cellCount; i++) {
      _state[i] = s.states[i];
    }
    _cookies.setAll(0, s.cookies);
    _hearts = s.hearts;
    _started = s.started;
    _turns = s.turns;
    _calms = s.calms;
    _flees = s.flees;
    _fed
      ..clear()
      ..addAll(s.fed);
    _undoUsed = true;
    _undo = null;
    return const [UndoApplied()];
  }

  /// 연속 성공 선물: 막 시작한 판(첫 칸만 연 뒤)에서 안전한 칸을 [count]개까지 열어 준다. 턴을 쓰지 않는다.
  /// 열린 곳에서 가장 먼 숫자 칸을 골라 새 단서를 준다. 판이 너무 쉬워지지 않게 남은 빈 칸의 1/3까지만.
  List<GameEvent> openGift(int count) {
    if (!_started || _turns != 1 || _status != GameStatus.playing || _timers.isNotEmpty) return const [];
    List<int> candidates() => [
      for (var i = 0; i < cellCount; i++)
        if (_state[i] == CellState.closed && puzzle.weights[i] == 0 && puzzle.sniff(i) > 0 && !puzzle.fog.containsKey(i)) i,
    ];
    final n = min(count, candidates().length ~/ 3);
    final opened = <int>[];
    for (var k = 0; k < n; k++) {
      double far(int c) {
        var d = double.infinity;
        for (var i = 0; i < cellCount; i++) {
          if (_state[i] == CellState.opened) d = min(d, layout.distance(c, i).toDouble());
        }
        return d;
      }

      final pick = candidates().reduce((a, b) => far(b) > far(a) ? b : a);
      _state[pick] = CellState.opened;
      opened.add(pick);
    }
    if (opened.isEmpty) return const [];
    _undo = null; // 선물까지 되돌리지는 않는다
    return [GiftOpened(opened)];
  }

  /// 이어 하기: 실패한 판을 하트 1개로 이어 간다(판당 1회). 돌던 타이머는 그대로.
  List<GameEvent> revive() {
    if (!canRevive) return const [ActionRejected(RejectReason.reviveUnavailable)];
    _revives++;
    _hearts = 1;
    _status = GameStatus.playing;
    _undo = null;
    final ev = <GameEvent>[Revived(_hearts)];
    _checkEnd(ev, <int>{});
    return ev;
  }

  /// 힌트: 지금 보이는 정보만으로 확정되는 칸 하나와 이유. 없으면 null. 턴을 쓰지 않는다.
  Hint? hint() {
    if (_status != GameStatus.playing) return null;
    final h = findHint(this);
    if (h != null) _hints++;
    return h;
  }

  // ---- 풀던 판 저장 ----

  /// 풀던 판을 저장할 값. 아직 시작하지 않았거나 끝난 판은 null.
  Map<String, dynamic>? toSave() {
    if (!_started || _status != GameStatus.playing) return null;
    return {
      'rows': puzzle.toRows(),
      'rules': puzzle.rulesKey,
      'hex': layout.isHex,
      'startCol': puzzle.startCol,
      'startRow': puzzle.startRow,
      'par': puzzle.parSeconds,
      'name': puzzle.name,
      'state': [for (final s in _state) s.index].join(),
      'cookies': _cookies.join(),
      'fed': _fed.toList(),
      'timers': [
        for (final e in _timers.entries) [e.key, e.value],
      ],
      'hearts': _hearts,
      'turns': _turns,
      'calms': _calms,
      'flees': _flees,
      'undoUsed': _undoUsed,
      'revives': _revives,
      'hints': _hints,
    };
  }

  /// [toSave]로 저장한 판을 되살린다. [expected]가 있으면 같은 판일 때만(업데이트로 판이 바뀌면 버린다).
  /// 값이 맞지 않으면 null.
  static MarmotGame? fromSave(Map<String, dynamic> j, {Puzzle? expected}) {
    try {
      final p = Puzzle.fromRows(
        (j['rows'] as List).cast<String>(),
        startCol: j['startCol'] as int,
        startRow: j['startRow'] as int,
        parSeconds: j['par'] as int,
        name: j['name'] as String,
        hex: j['hex'] as bool,
      );
      if (expected != null &&
          (p.start != expected.start || p.toRows().join('/') != expected.toRows().join('/'))) {
        return null;
      }
      final g = MarmotGame(expected ?? p);
      // 냇물·안개·짝꿍이 있는 판은 저장에 이름표만 남긴다. 다르면(업데이트로 바뀌면) 버린다.
      if ((j['rules'] ?? p.rulesKey) != g.puzzle.rulesKey) return null;
      final state = j['state'] as String, cookies = j['cookies'] as String;
      final hearts = j['hearts'] as int;
      if (state.length != g.cellCount || cookies.length != g.cellCount) return null;
      if (hearts < 1 || hearts > g.maxHearts) return null;
      for (var i = 0; i < g.cellCount; i++) {
        g._state[i] = CellState.values[int.parse(state[i])];
        g._cookies[i] = int.parse(cookies[i]);
      }
      g._fed.addAll((j['fed'] as List).cast<int>());
      for (final t in (j['timers'] as List).cast<List>()) {
        g._timers[t[0] as int] = t[1] as int;
      }
      g._hearts = hearts;
      g._turns = j['turns'] as int;
      g._calms = j['calms'] as int;
      g._flees = j['flees'] as int;
      g._undoUsed = j['undoUsed'] as bool;
      g._revives = j['revives'] as int;
      g._hints = j['hints'] as int;
      g._started = true;
      return g;
    } catch (_) {
      return null;
    }
  }

  // ---- 내부 ----

  RejectReason? _check(int cell, {bool needStart = false}) {
    if (_status != GameStatus.playing) return RejectReason.notPlaying;
    if (cell < 0 || cell >= cellCount) return RejectReason.notClosed;
    if (!_started && requireStartFirst && !(needStart && cell == puzzle.start)) {
      return RejectReason.mustOpenStart;
    }
    if (!_started && !requireStartFirst && !needStart) return RejectReason.mustOpenStart;
    return null;
  }

  /// 턴 하나를 쓰는 동작 공통 처리.
  List<GameEvent> _act(void Function(List<GameEvent> ev, Set<int> woken) body) {
    final snap = _timers.isEmpty ? _Snapshot(this) : null;
    final wasComplete = allEmptyOpened;
    final ev = <GameEvent>[];
    final woken = <int>{};
    body(ev, woken);
    _turns++;
    _tickTimers(ev, woken);
    // 닫힌 칸이 하나도 없으면 할 수 있는 동작이 없으니 타이머를 끝까지 돌린다(판정은 모두 성공).
    while (_timers.isNotEmpty && _hearts > 0 && !_hasClosedCell) {
      _tickTimers(ev, <int>{});
    }
    if (!instantJudge) _updateFed(ev);
    _checkEnd(ev, woken, justCompleted: !wasComplete && allEmptyOpened);
    // 타이머가 얽히지 않고 하트를 잃지 않은 동작만 되돌릴 수 있다(찍어 보고 되돌리는 꼼수 방지).
    final timerInvolved = ev.any((e) => e is MarmotWoke || e is TimerTicked || e is EmptyGuessed);
    if (!_undoUsed) _undo = (snap != null && !timerInvolved) ? snap : null;
    return ev;
  }

  void _openCells(List<int> cells, List<GameEvent> ev, Set<int> woken) {
    final at = ev.length; // 열린 칸 알림은 이 동작에서 앞서 생긴 이벤트 뒤, 깨어남보다 앞에 둔다.
    final opened = <int>[];
    final queue = Queue<int>();
    for (final c in cells) {
      if (puzzle.weights[c] > 0) {
        _wake(c, WakeCause.opened, ev, woken);
      } else {
        queue.add(c);
      }
    }
    while (queue.isNotEmpty) {
      final c = queue.removeFirst();
      if (_state[c] != CellState.closed || _cookies[c] > 0) continue;
      _state[c] = CellState.opened;
      opened.add(c);
      if (puzzle.sniff(c) == 0) {
        for (final n in layout.neighbors[c]) {
          if (_state[n] == CellState.closed && _cookies[n] == 0) queue.add(n);
        }
      }
    }
    if (opened.isNotEmpty) ev.insert(at, CellsOpened(opened));
  }

  /// 쌀과자가 무게만큼 놓인 닫힌 칸 가운데, 보이는 숫자만으로 그 무게가 확정되는 칸은
  /// 마멋이 나와 먹는다([MarmotFed]). 확정 여부는 힌트와 같은 추리 엔진으로 본다.
  void _updateFed(List<GameEvent> ev) {
    if (!revealFed || !_started || _hearts <= 0) return;
    final cand = <int>[];
    for (var i = 0; i < cellCount; i++) {
      final w = puzzle.weights[i];
      if (w > 0 && _state[i] == CellState.closed && _cookies[i] == w && !_fed.contains(i)) cand.add(i);
    }
    if (cand.isEmpty) return;
    final d = Deducer(layout, totalWeight, pairs: puzzle.pairs);
    for (var i = 0; i < cellCount; i++) {
      final st = _state[i];
      if (st == CellState.opened) {
        d.addClue(puzzle, i);
      } else if (st != CellState.closed || _fed.contains(i)) {
        d.fix(i, puzzle.weights[i]);
      }
    }
    try {
      d.deduceAll();
    } on StateError {
      return;
    }
    final newly = [
      for (final c in cand)
        if (d.isKnown(c) && d.valueOf(c) == puzzle.weights[c]) c,
    ];
    if (newly.isEmpty) return;
    _fed.addAll(newly);
    ev.add(MarmotFed([for (final c in newly) (c, puzzle.weights[c])]));
  }

  void _wake(int cell, WakeCause cause, List<GameEvent> ev, Set<int> woken) {
    if (_cookies[cell] > 0) {
      _cookies[cell] = 0;
      ev.add(CookiesReturned([cell]));
    }
    woken.add(cell);
    ev.add(MarmotWoke(cell, puzzle.weights[cell], cause, timerTurns));
    if (timerTurns <= 0) {
      // 봐주는 턴 없음: 그 마멋만 바로 도망(연쇄 없음).
      _state[cell] = CellState.fled;
      _flees++;
      if (_hearts > 0) _hearts--;
      ev.add(MarmotFled(cell, puzzle.weights[cell], _hearts));
      return;
    }
    _state[cell] = CellState.awake;
    _timers[cell] = timerTurns;
  }

  void _tickTimers(List<GameEvent> ev, Set<int> woken) {
    final due = <int>[];
    for (final cell in _timers.keys.toList()) {
      if (woken.contains(cell)) continue;
      final t = _timers[cell]! - 1;
      _timers[cell] = t;
      ev.add(TimerTicked(cell, t));
      if (t <= 0) due.add(cell);
    }
    for (final cell in due) {
      _judge(cell, ev, woken);
    }
  }

  /// 깨어난 마멋 주변 8칸 판정.
  void _judge(int cell, List<GameEvent> ev, Set<int> woken) {
    _timers.remove(cell);
    var ok = true;
    for (final n in layout.neighbors[cell]) {
      if (_state[n] != CellState.closed) continue;
      if (_cookies[n] != puzzle.weights[n]) {
        ok = false;
        break;
      }
    }
    final w = puzzle.weights[cell];
    if (ok) {
      _state[cell] = CellState.calmed;
      _calms++;
      ev.add(MarmotCalmed(cell, w));
      return;
    }
    _state[cell] = CellState.fled;
    _flees++;
    if (_hearts > 0) _hearts--;
    ev.add(MarmotFled(cell, w, _hearts));
    final returned = <int>[];
    final toWake = <int>[];
    for (final n in layout.neighbors[cell]) {
      if (_state[n] != CellState.closed) continue;
      final nw = puzzle.weights[n];
      if (nw == 0) {
        if (_cookies[n] > 0) {
          _cookies[n] = 0;
          returned.add(n);
        }
      } else if (_cookies[n] != nw) {
        toWake.add(n);
      }
    }
    if (returned.isNotEmpty) ev.add(CookiesReturned(returned));
    for (final n in toWake) {
      _wake(n, WakeCause.chain, ev, woken);
    }
  }

  /// 숨은 마멋이 하나도 안 남았으면 남은 빈 칸을 모두 연다(놓는 순간 판정일 때만).
  void _openRest(List<GameEvent> ev) {
    if (_timers.isNotEmpty) return;
    final rest = <int>[];
    for (var i = 0; i < cellCount; i++) {
      if (_state[i] != CellState.closed) continue;
      if (puzzle.weights[i] == 0) {
        rest.add(i);
      } else if (!_fed.contains(i)) {
        return;
      }
    }
    if (rest.isEmpty) return;
    for (final i in rest) {
      _state[i] = CellState.opened;
    }
    ev.add(RestOpened(rest));
  }

  void _checkEnd(List<GameEvent> ev, Set<int> woken, {bool justCompleted = false}) {
    if (_hearts <= 0) {
      _status = GameStatus.failed;
      ev.add(GameFailed(canRevive));
      return;
    }
    if (instantJudge) _openRest(ev);
    if (!allEmptyOpened) return;
    // 마감 판정(rules.md "클리어 판정"):
    //  가. 이번 동작이 마지막 빈 칸을 열었으면, 쌀과자 양이 틀린(1개 이상인데 다른) 마멋이 깬다.
    //  나. 그 뒤에는 숨은 마멋 모두에 쌀과자가 있고 주머니가 0일 때(다 놓았을 때) 틀린 마멋이 깬다.
    //  쌀과자가 하나도 없는 마멋은 "아직 안 줌"으로 보고 깨우지 않는다.
    var allGiven = true;
    for (var i = 0; i < cellCount; i++) {
      if (puzzle.weights[i] > 0 && _state[i] == CellState.closed && _cookies[i] == 0) allGiven = false;
    }
    final submit = justCompleted || (allGiven && pouch == 0);
    if (submit) {
      for (var i = 0; i < cellCount; i++) {
        final w = puzzle.weights[i];
        final c = _cookies[i];
        if (w > 0 && _state[i] == CellState.closed && c > 0 && c != w) {
          _wake(i, WakeCause.wrongAtEnd, ev, woken);
        }
      }
      if (_hearts <= 0) {
        _status = GameStatus.failed;
        ev.add(GameFailed(canRevive));
        return;
      }
    }
    var allCorrect = true;
    for (var i = 0; i < cellCount; i++) {
      final w = puzzle.weights[i];
      if (w > 0 && _state[i] == CellState.closed && _cookies[i] != w) allCorrect = false;
    }
    if (allCorrect && _timers.isEmpty) {
      _status = GameStatus.cleared;
      ev.add(GameCleared(stars));
    }
  }
}
