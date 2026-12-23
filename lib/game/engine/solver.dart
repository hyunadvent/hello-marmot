/// 풀이 검사기와 추리 엔진. 순수 Dart.
///
/// 칸마다 가능한 무게 집합(0~3, 4비트 마스크)을 들고, 열린 칸의 킁킁 숫자(주변 무게 합)와
/// 쌀과자 주머니(판 전체 무게 합)를 제약으로 써서 확정되는 칸을 찾는다.
/// 추리 단계(약한 것부터):
///  1. 경계 전파: 각 합 제약의 최소·최대로 칸마다 가능한 값을 줄인다.
///  2. 가정 검사(SAC): 칸 하나에 값을 가정하고 전파해 모순이면 그 값을 지운다.
///  3. 소구역 전수 조사: 작은 경계 묶음의 모든 배치를 따지고 주머니 합까지 맞춘다.
/// 모든 단계는 "가능한 해가 없는 값만 지운다"는 점에서 안전(sound)하다.
library;

import 'dart:typed_data';

import 'board.dart';

const int _full = 0xF; // {0,1,2,3}

final List<int> _minOf = List.generate(16, (m) {
  for (var v = 0; v < 4; v++) {
    if (m & (1 << v) != 0) return v;
  }
  return 99;
});

final List<int> _maxOf = List.generate(16, (m) {
  for (var v = 3; v >= 0; v--) {
    if (m & (1 << v) != 0) return v;
  }
  return -99;
});

final List<int> _popCount = List.generate(16, (m) {
  var c = 0;
  for (var v = 0; v < 4; v++) {
    if (m & (1 << v) != 0) c++;
  }
  return c;
});

/// lo~hi 값만 담은 마스크.
int _rangeMask(int lo, int hi) {
  if (lo < 0) lo = 0;
  if (hi > 3) hi = 3;
  if (lo > hi) return 0;
  var m = 0;
  for (var v = lo; v <= hi; v++) {
    m |= 1 << v;
  }
  return m;
}

/// 마스크가 값 하나뿐이면 그 값, 아니면 -1.
int singleValue(int mask) => _popCount[mask] == 1 ? _minOf[mask] : -1;

/// 추리가 어느 단계에서 나왔는지(힌트 설명용).
enum DeductionTier {
  /// 숫자 하나만 보고 알 수 있음.
  single,

  /// 여러 숫자를 이어서 알 수 있음(주머니 제외).
  chain,

  /// 쌀과자 주머니(남은 무게 합)까지 써야 알 수 있음.
  pouch,

  /// 값을 가정해 보면 모순이 생김.
  contradiction,

  /// 작은 구역의 가능한 배치를 모두 따져야 알 수 있음.
  exhaustive,
}

class _Constraint {
  _Constraint(this.source, this.cells, this.target, [int? high]) : high = high ?? target;

  /// 숫자 칸 번호. 주머니 제약은 -1.
  final int source;
  final Int32List cells;

  /// 합의 범위(안개 숫자만 둘이 다르다).
  final int target;
  final int high;
}

/// 칸별 가능한 무게 집합과 합 제약을 들고 추리하는 엔진.
class Deducer {
  Deducer(this.layout, this.totalWeight, {this.pairs = false})
    : dom = Uint8List(layout.length)..fillRange(0, layout.length, _full),
      _cellCons = List.generate(layout.length, (_) => <int>[]) {
    _constraints.add(_Constraint(-1, Int32List.fromList(List.generate(layout.length, (i) => i)), totalWeight));
    for (final l in _cellCons) {
      l.add(0);
    }
  }

  final BoardLayout layout;
  final int totalWeight;

  /// 짝꿍 규칙(마멋마다 이웃한 마멋이 딱 하나)도 추리에 쓴다.
  final bool pairs;

  /// 칸마다 가능한 무게 마스크(비트 v = 무게 v 가능).
  final Uint8List dom;

  final List<_Constraint> _constraints = [];
  final List<List<int>> _cellCons;
  final Set<int> _numberCells = {};

  /// 전수 조사할 구역 최대 칸 수.
  int exhaustiveLimit = 14;

  /// 전수 조사 한 구역당 최대 탐색 수.
  int exhaustiveNodeLimit = 60000;

  bool isKnown(int cell) => _popCount[dom[cell]] == 1;
  int valueOf(int cell) => singleValue(dom[cell]);
  bool hasNumber(int cell) => _numberCells.contains(cell);
  Iterable<int> get numberCells => _numberCells;

  bool get allKnown {
    for (var i = 0; i < dom.length; i++) {
      if (_popCount[dom[i]] != 1) return false;
    }
    return true;
  }

  /// 무게가 확정된 칸으로 고정(열린 빈 칸·드러난 마멋).
  void fix(int cell, int weight) {
    dom[cell] &= 1 << weight;
  }

  /// 연 칸 [cell]에 보이는 단서(또렷한 숫자 또는 안개 숫자)를 더한다.
  void addClue(Puzzle p, int cell) {
    final low = p.fog[cell];
    low == null ? addNumber(cell, p.sniff(cell)) : addNumber(cell, low, high: low + 1);
  }

  /// 열린 칸의 킁킁 숫자를 제약으로 더한다(칸 자신은 0으로 고정). [high]가 있으면 합이 그 사이 어디든 된다.
  void addNumber(int cell, int sniff, {int? high}) {
    fix(cell, 0);
    if (!_numberCells.add(cell)) return;
    final idx = _constraints.length;
    _constraints.add(_Constraint(cell, Int32List.fromList(layout.neighbors[cell]), sniff, high));
    for (final n in layout.neighbors[cell]) {
      _cellCons[n].add(idx);
    }
  }

  /// 숫자 칸 주변에 있으면서 아직 정해지지 않은 칸(경계 칸).
  List<int> frontier() {
    final out = <int>[];
    for (var i = 0; i < dom.length; i++) {
      if (_popCount[dom[i]] == 1) continue;
      for (final ci in _cellCons[i]) {
        if (ci != 0) {
          out.add(i);
          break;
        }
      }
    }
    return out;
  }

  /// 경계 전파. 모순이면 false.
  bool propagate({Uint8List? on, bool useGlobal = true, Iterable<int>? only}) {
    final d = on ?? dom;
    var next = only;
    while (true) {
      if (!_propagateSums(d, useGlobal, next)) return false;
      if (!pairs) return true;
      final touched = <int>{};
      if (!_propagatePairs(d, touched)) return false;
      if (touched.isEmpty) return true;
      next = touched;
    }
  }

  /// 짝꿍 규칙으로 칸을 줄인다. 바뀐 칸에 걸린 합 제약 번호를 [touched]에 모은다. 모순이면 false.
  bool _propagatePairs(Uint8List d, Set<int> touched) {
    var again = true;
    bool keep(int c, int mask) {
      final m = d[c] & mask;
      if (m == d[c]) return true;
      d[c] = m;
      again = true;
      touched.addAll(_cellCons[c]);
      return m != 0;
    }

    while (again) {
      again = false;
      for (var c = 0; c < d.length; c++) {
        if (d[c] == 1) continue;
        var sure = 0, maybe = 0, last = -1;
        for (final n in layout.neighbors[c]) {
          if (d[n] & 1 == 0) {
            sure++;
          } else if (d[n] != 1) {
            maybe++;
            last = n;
          }
        }
        if (sure > 1 || sure + maybe == 0) {
          if (!keep(c, 1)) return false;
          continue;
        }
        if (d[c] & 1 != 0) continue;
        // 마멋이 확실한 칸: 짝을 찾았으면 나머지 이웃은 비었고, 짝이 될 칸이 하나뿐이면 거기 있다.
        if (sure == 1 && maybe > 0) {
          for (final n in layout.neighbors[c]) {
            if (d[n] & 1 != 0 && !keep(n, 1)) return false;
          }
        } else if (sure == 0 && maybe == 1) {
          if (!keep(last, 0xE)) return false;
        }
      }
    }
    return true;
  }

  bool _propagateSums(Uint8List d, bool useGlobal, Iterable<int>? only) {
    final n = _constraints.length;
    final inQueue = Uint8List(n);
    final queue = <int>[];
    for (final k in only ?? List.generate(n, (i) => i)) {
      if (!useGlobal && k == 0) continue;
      if (inQueue[k] == 0) {
        inQueue[k] = 1;
        queue.add(k);
      }
    }
    var head = 0;
    while (head < queue.length) {
      final k = queue[head++];
      inQueue[k] = 0;
      final con = _constraints[k];
      final cells = con.cells;
      var lo = 0, hi = 0;
      for (var j = 0; j < cells.length; j++) {
        final m = d[cells[j]];
        lo += _minOf[m];
        hi += _maxOf[m];
      }
      final t = con.target, h = con.high;
      if (lo > h || hi < t) return false;
      if (lo == hi) continue;
      for (var j = 0; j < cells.length; j++) {
        final c = cells[j];
        final m = d[c];
        if (_popCount[m] == 1) continue;
        final mn = _minOf[m], mx = _maxOf[m];
        final nm = m & _rangeMask(t - (hi - mx), h - (lo - mn));
        if (nm == m) continue;
        if (nm == 0) return false;
        d[c] = nm;
        lo += _minOf[nm] - mn;
        hi += _maxOf[nm] - mx;
        for (final k2 in _cellCons[c]) {
          if (k2 == k) continue;
          if (!useGlobal && k2 == 0) continue;
          if (inQueue[k2] == 0) {
            inQueue[k2] = 1;
            queue.add(k2);
          }
        }
      }
    }
    return true;
  }

  /// 숫자 제약 하나만 단독으로 적용했을 때 칸별 마스크(힌트 1단계용, dom은 바꾸지 않음).
  Map<int, int> singleConstraintView(int numberCell) {
    final k = _constraints.indexWhere((c) => c.source == numberCell);
    final out = <int, int>{};
    if (k < 0) return out;
    final con = _constraints[k];
    var lo = 0, hi = 0;
    for (final c in con.cells) {
      lo += _minOf[dom[c]];
      hi += _maxOf[dom[c]];
    }
    for (final c in con.cells) {
      final m = dom[c];
      out[c] = m & _rangeMask(con.target - (hi - _maxOf[m]), con.high - (lo - _minOf[m]));
    }
    return out;
  }

  /// 가정 검사 한 바퀴. 지운 값이 있으면 true. 모순 발견 시 [StateError].
  /// [stopWhenZero]가 참이면 새로 0으로 확정된 칸이 생기는 즉시 멈춘다.
  bool probeAll({bool stopWhenZero = false, Set<int>? zeroIgnore}) {
    var changed = false;
    final scratch = Uint8List(dom.length);
    for (final x in frontier()) {
      final m = dom[x];
      if (_popCount[m] <= 1) continue;
      var keep = m;
      for (var v = 0; v < 4; v++) {
        if (m & (1 << v) == 0) continue;
        scratch.setAll(0, dom);
        scratch[x] = 1 << v;
        if (!propagate(on: scratch, only: _cellCons[x])) keep &= ~(1 << v);
      }
      if (keep != m) {
        if (keep == 0) throw StateError('모순: 칸 $x에 가능한 값이 없습니다');
        dom[x] = keep;
        if (!propagate(only: _cellCons[x])) throw StateError('모순: 전파 실패');
        changed = true;
        if (stopWhenZero && _hasNewZero(zeroIgnore)) return true;
      }
    }
    return changed;
  }

  bool _hasNewZero(Set<int>? ignore) {
    for (var i = 0; i < dom.length; i++) {
      if (dom[i] == 1 && !_numberCells.contains(i) && !(ignore?.contains(i) ?? false)) return true;
    }
    return false;
  }

  /// 소구역 전수 조사 + 주머니 합. 지운 값이 있으면 true.
  bool exhaustive() {
    final front = frontier();
    if (front.isEmpty) return false;
    final frontSet = front.toSet();
    // 경계 칸을 숫자 제약으로 이어 구역으로 묶는다.
    final comp = <int, int>{};
    final comps = <List<int>>[];
    for (final s in front) {
      if (comp.containsKey(s)) continue;
      final id = comps.length;
      final list = <int>[];
      final stack = [s];
      comp[s] = id;
      while (stack.isNotEmpty) {
        final c = stack.removeLast();
        list.add(c);
        for (final k in _cellCons[c]) {
          if (k == 0) continue;
          for (final o in _constraints[k].cells) {
            if (frontSet.contains(o) && !comp.containsKey(o)) {
              comp[o] = id;
              stack.add(o);
            }
          }
        }
      }
      comps.add(list);
    }

    // 정해진 칸 무게 합, 내부 칸(경계 아님·미정) 범위.
    var fixedSum = 0, inLo = 0, inHi = 0;
    for (var i = 0; i < dom.length; i++) {
      final m = dom[i];
      if (_popCount[m] == 1) {
        fixedSum += _minOf[m];
      } else if (!frontSet.contains(i)) {
        inLo += _minOf[m];
        inHi += _maxOf[m];
      }
    }
    final remaining = totalWeight - fixedSum;

    // 구역마다 가능한 합 집합과 (칸, 값) → 가능한 합 집합.
    final compSums = <List<bool>>[];
    final compCellSums = <Map<int, List<List<bool>>>?>[];
    for (final cells in comps) {
      final r = cells.length <= exhaustiveLimit ? _enumerate(cells) : null;
      if (r == null) {
        var lo = 0, hi = 0;
        for (final c in cells) {
          lo += _minOf[dom[c]];
          hi += _maxOf[dom[c]];
        }
        final sums = List<bool>.filled(hi + 1, false);
        for (var s = lo; s <= hi; s++) {
          sums[s] = true;
        }
        compSums.add(sums);
        compCellSums.add(null);
      } else {
        compSums.add(r.$1);
        compCellSums.add(r.$2);
      }
    }

    var changed = false;

    // 내부 칸: 경계 구역 합으로 만들 수 있는 값들에서 내부 합으로 필요한 값의 집합을 구한다.
    final interior = [
      for (var i = 0; i < dom.length; i++)
        if (_popCount[dom[i]] != 1 && !frontSet.contains(i)) i,
    ];
    if (interior.isNotEmpty) {
      var all = [true];
      for (final s in compSums) {
        final next = List<bool>.filled(all.length + s.length - 1, false);
        for (var a = 0; a < all.length; a++) {
          if (!all[a]) continue;
          for (var b = 0; b < s.length; b++) {
            if (s[b]) next[a + b] = true;
          }
        }
        all = next;
      }
      // 내부 합으로 가능한 값: remaining − (경계 합), [inLo, inHi] 안.
      final need = <int>[
        for (var s = 0; s < all.length; s++)
          if (all[s] && remaining - s >= inLo && remaining - s <= inHi) remaining - s,
      ];
      if (need.isEmpty) throw StateError('모순: 내부 칸 합을 맞출 수 없습니다');
      for (final c in interior) {
        final m = dom[c];
        final oLo = inLo - _minOf[m], oHi = inHi - _maxOf[m];
        var keep = 0;
        for (var v = 0; v < 4; v++) {
          if (m & (1 << v) == 0) continue;
          // 다른 내부 칸 값이 구간이라 가정(전체 0~3 또는 구간 마스크): 합 S − v가 [oLo, oHi] 안이면 가능.
          if (need.any((s) => s - v >= oLo && s - v <= oHi)) keep |= 1 << v;
        }
        if (keep != m) {
          if (keep == 0) throw StateError('모순: 내부 칸 $c에 가능한 값이 없습니다');
          dom[c] = keep;
          changed = true;
        }
      }
    }

    for (var ci = 0; ci < comps.length; ci++) {
      final cellSums = compCellSums[ci];
      if (cellSums == null) continue;
      // 다른 구역 + 내부 칸으로 만들 수 있는 합.
      var others = List<bool>.filled(inHi - inLo + 1, true);
      var othersBase = inLo;
      for (var cj = 0; cj < comps.length; cj++) {
        if (cj == ci) continue;
        final s = compSums[cj];
        final next = List<bool>.filled(others.length + s.length - 1, false);
        for (var a = 0; a < others.length; a++) {
          if (!others[a]) continue;
          for (var b = 0; b < s.length; b++) {
            if (s[b]) next[a + b] = true;
          }
        }
        others = next;
      }
      bool feasible(int compSum) {
        final need = remaining - compSum - othersBase;
        return need >= 0 && need < others.length && others[need];
      }

      for (final c in comps[ci]) {
        final m = dom[c];
        var keep = 0;
        final perVal = cellSums[c]!;
        for (var v = 0; v < 4; v++) {
          if (m & (1 << v) == 0) continue;
          final sums = perVal[v];
          for (var s = 0; s < sums.length; s++) {
            if (sums[s] && feasible(s)) {
              keep |= 1 << v;
              break;
            }
          }
        }
        if (keep != m) {
          if (keep == 0) throw StateError('모순: 전수 조사에서 칸 $c에 가능한 값이 없습니다');
          dom[c] = keep;
          changed = true;
        }
      }
    }
    if (changed && !propagate()) throw StateError('모순: 전수 조사 뒤 전파 실패');
    return changed;
  }

  /// 구역의 모든 배치를 따진다. (가능한 합 집합, 칸 → 값 → 가능한 합 집합). 너무 많으면 null.
  (List<bool>, Map<int, List<List<bool>>>)? _enumerate(List<int> cells) {
    final maxSum = cells.length * 3;
    final sums = List<bool>.filled(maxSum + 1, false);
    final cellSums = <int, List<List<bool>>>{
      for (final c in cells) c: List.generate(4, (_) => List<bool>.filled(maxSum + 1, false)),
    };
    // 관련 숫자 제약.
    final consIdx = <int>{};
    for (final c in cells) {
      for (final k in _cellCons[c]) {
        if (k != 0) consIdx.add(k);
      }
    }
    final cons = consIdx.toList();
    final d = Uint8List.fromList(dom);
    final assign = List<int>.filled(cells.length, 0);
    var nodes = 0;
    var aborted = false;

    bool consistent() {
      for (final k in cons) {
        final con = _constraints[k];
        var lo = 0, hi = 0;
        for (final c in con.cells) {
          lo += _minOf[d[c]];
          hi += _maxOf[d[c]];
        }
        if (lo > con.high || hi < con.target) return false;
      }
      return true;
    }

    void rec(int i, int sum) {
      if (aborted) return;
      if (++nodes > exhaustiveNodeLimit) {
        aborted = true;
        return;
      }
      if (i == cells.length) {
        sums[sum] = true;
        for (var j = 0; j < cells.length; j++) {
          cellSums[cells[j]]![assign[j]][sum] = true;
        }
        return;
      }
      final c = cells[i];
      final m = dom[c];
      for (var v = 0; v < 4; v++) {
        if (m & (1 << v) == 0) continue;
        d[c] = 1 << v;
        assign[i] = v;
        if (consistent()) rec(i + 1, sum + v);
      }
      d[c] = m;
    }

    rec(0, 0);
    if (aborted) return null;
    return (sums, cellSums);
  }

  /// 전파 → 가정 검사 → 전수 조사 순으로 더 줄일 게 없을 때까지. 마지막으로 쓴 단계를 돌려준다.
  DeductionTier? deduceAll({bool useExhaustive = true}) {
    DeductionTier? used;
    if (!propagate()) throw StateError('모순: 처음 전파 실패');
    while (true) {
      if (allKnown) return used;
      if (probeAll()) {
        used = DeductionTier.contradiction;
        continue;
      }
      if (useExhaustive && exhaustive()) {
        used = DeductionTier.exhaustive;
        continue;
      }
      return used;
    }
  }

  Deducer copy({bool? pairs}) {
    final d =
        Deducer(layout, totalWeight, pairs: pairs ?? this.pairs)
          ..exhaustiveLimit = exhaustiveLimit
          ..exhaustiveNodeLimit = exhaustiveNodeLimit;
    for (final c in _constraints.skip(1)) {
      d.addNumber(c.source, c.target, high: c.high);
    }
    d.dom.setAll(0, dom);
    return d;
  }
}

/// 풀이 검사 결과.
class SolveReport {
  SolveReport({
    required this.solved,
    required this.revealed,
    required this.known,
    required this.steps,
    required this.hardestTier,
    required this.deducer,
  });

  /// 찍기 없이 모든 칸(빈 칸 위치와 마멋 무게)이 확정됐는지.
  final bool solved;

  /// 시뮬레이션에서 연 칸들.
  final Set<int> revealed;

  /// 확정된 칸 수.
  final int known;

  /// 여는 단계 수(한 번에 여러 칸을 열면 1단계).
  final int steps;

  /// 풀이에 필요했던 가장 어려운 추리 단계.
  final DeductionTier hardestTier;

  /// 마지막 추리 상태(생성기가 막힌 곳을 고칠 때 씀).
  final Deducer deducer;
}

/// 판이 시작 칸에서 찍기 없이 끝까지 풀리는지 검사한다.
///
/// 플레이어가 아는 것: 판 크기, 열린 칸의 킁킁 숫자, 쌀과자 주머니(판 전체 무게 합).
/// 마멋 수·덩치 비율은 모른다고 보고 모든 미정 칸은 0~3 중 하나로 둔다.
/// [useExhaustive]를 끄면 소구역 전수 조사 없이 검사한다.
/// [stopWhen]은 새로 알아낸 칸을 열기 전마다 불리고, 참을 돌려주면 거기서 멈춘다(힌트용).
SolveReport solvePuzzle(Puzzle puzzle, {bool useExhaustive = true, bool Function(Deducer d)? stopWhen}) {
  final layout = puzzle.layout;
  final d = Deducer(layout, puzzle.totalWeight, pairs: puzzle.pairs);
  final revealed = <int>{};
  var steps = 0;
  var hardest = DeductionTier.chain;

  void reveal(int cell) {
    final stack = [cell];
    while (stack.isNotEmpty) {
      final c = stack.removeLast();
      if (!revealed.add(c)) continue;
      if (puzzle.weights[c] != 0) {
        throw StateError('검사기 오류: 마멋 칸 $c를 안전하다고 판단했습니다');
      }
      d.addClue(puzzle, c);
      if (puzzle.sniff(c) == 0) {
        for (final n in layout.neighbors[c]) {
          if (!revealed.contains(n)) stack.add(n);
        }
      }
    }
  }

  if (puzzle.weights[puzzle.start] != 0) {
    return SolveReport(solved: false, revealed: revealed, known: 0, steps: 0, hardestTier: hardest, deducer: d);
  }
  reveal(puzzle.start);
  steps = 1;

  while (true) {
    if (!d.propagate()) throw StateError('검사기 오류: 전파 모순');
    if (stopWhen != null && stopWhen(d)) break;
    var toOpen = _safeUnrevealed(d, revealed);
    if (toOpen.isEmpty && !d.allKnown) {
      if (d.probeAll(stopWhenZero: true, zeroIgnore: revealed)) {
        if (hardest.index < DeductionTier.contradiction.index) hardest = DeductionTier.contradiction;
      } else if (useExhaustive && d.exhaustive()) {
        hardest = DeductionTier.exhaustive;
      } else {
        break;
      }
      toOpen = _safeUnrevealed(d, revealed);
      if (toOpen.isEmpty) continue;
      if (stopWhen != null && stopWhen(d)) break;
    }
    if (toOpen.isEmpty) break;
    for (final c in toOpen) {
      reveal(c);
    }
    steps++;
  }

  var known = 0;
  for (var i = 0; i < layout.length; i++) {
    if (d.isKnown(i)) known++;
  }
  return SolveReport(
    solved: d.allKnown,
    revealed: revealed,
    known: known,
    steps: steps,
    hardestTier: hardest,
    deducer: d,
  );
}

List<int> _safeUnrevealed(Deducer d, Set<int> revealed) {
  final out = <int>[];
  for (var i = 0; i < d.dom.length; i++) {
    if (d.dom[i] == 1 && !revealed.contains(i)) out.add(i);
  }
  return out;
}

/// 판이 찍기 없이 풀리는지만 알려 준다.
bool isNoGuessSolvable(Puzzle puzzle) => solvePuzzle(puzzle).solved;
