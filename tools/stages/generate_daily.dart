// 오늘의 마멋 판(12주 × 요일 7개)을 미리 만들어 lib/game/engine/daily_data.dart 로 저장한다.
//
// 실행: dart run tools/stages/generate_daily.dart
// 스테이지와 같은 생성기·풀이 검사기를 쓴다. 월·화·수는 숫자 이어 보기까지만, 목요일부터는 가정 검사도 된다.
// 목표 추리 단계 수에 맞는 판이 나오면 바로 멈춘다. 뒤집거나 돌려서 앞선 주와 같아지는 판은 다시 뽑는다.
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:hello_marmot/game/engine/board.dart';
import 'package:hello_marmot/game/engine/daily.dart';
import 'package:hello_marmot/game/engine/generator.dart';
import 'package:hello_marmot/game/engine/solver.dart';

const _targetSteps = [5, 5, 6, 6, 8, 7, 9];
const _candidates = 300;

Future<void> main() async {
  final done = List<_Made?>.filled(dailyWeeks * 7, null);
  var next = 0;
  Future<void> worker() async {
    while (next < done.length) {
      final i = next++;
      done[i] = await Isolate.run(() => _make(i, 0));
      stdout.write('.');
    }
  }

  await Future.wait([for (var k = 0; k < max(1, Platform.numberOfProcessors ~/ 2); k++) worker()]);
  for (var day = 0; day < 7; day++) {
    final seen = <String>{};
    for (var i = day; i < done.length; i += 7) {
      for (var salt = 1; done[i]!.shapes.any(seen.contains); salt++) {
        done[i] = _make(i, salt);
        stdout.write('*');
      }
      seen.addAll(done[i]!.shapes);
    }
  }

  final out =
      StringBuffer()
        ..writeln('// 생성 파일: tools/stages/generate_daily.dart 가 만든다. 손으로 고치지 않는다.')
        ..writeln('// 모든 판은 풀이 검사기(solvePuzzle)로 찍기 없이 풀림을 확인했다.')
        ..writeln("import 'stages.dart';")
        ..writeln()
        ..writeln('const List<StoredBoard> storedDailies = [');
  for (final m in done) {
    out.write(m!.code);
  }
  out.writeln('];');
  File('lib/game/engine/daily_data.dart').writeAsStringSync(out.toString());
  stdout.writeln('\n저장: lib/game/engine/daily_data.dart');
}

/// 만든 판: 데이터 파일에 적을 글과 바꾼 모양 4가지.
typedef _Made = ({String code, Set<String> shapes});

_Made _make(int index, int salt) {
  final day = index % 7;
  final s = dailySpecs[day];
  final shape = s.isHex ? BoardLayout.hex(s.hexSize) : null;
  final rnd = Random(70000 + index + salt * 1009);
  final maxTier = day < 3 ? DeductionTier.chain : DeductionTier.contradiction;
  GenerateResult? best;
  var bestGap = 1 << 30;
  for (var k = 0; k < _candidates && bestGap > 0; k++) {
    final int sc, sr;
    if (shape != null) {
      final able = [
        for (var i = 0; i < shape.length; i++)
          if (shape.neighbors[i].length > 3) i,
      ];
      final at = able[rnd.nextInt(able.length)];
      (sc, sr) = (shape.colOf(at), shape.rowOf(at));
    } else {
      sc = 1 + rnd.nextInt(s.cols - 2);
      sr = 1 + rnd.nextInt(s.rows - 2);
    }
    final r = generatePuzzle(
      GenerateRequest(
        cols: s.cols,
        rows: s.rows,
        small: s.small,
        medium: s.medium,
        large: s.large,
        startCol: sc,
        startRow: sr,
        seed: 7000000 + index * 1000 + k + salt * 100000,
        parSeconds: s.parSeconds,
        hexSize: s.hexSize,
      ),
    );
    if (r.report.hardestTier.index > maxTier.index) continue;
    final gap = (r.report.steps - _targetSteps[day]).abs();
    if (gap < bestGap) {
      bestGap = gap;
      best = r;
    }
  }
  if (best == null) throw StateError('$index번: 조건에 맞는 판이 없습니다');
  final p = best.puzzle;
  final out = StringBuffer();
  out.writeln(
    '  // ${index ~/ 7 + 1}주 ${'월화수목금토일'[day]}: 작은:중간:큰 = ${p.composition}, '
    '추리 단계 ${best.report.steps}, 가장 어려운 추리 ${best.report.hardestTier.name}',
  );
  out.writeln('  StoredBoard(${index + 1}, [');
  for (final row in p.toRows()) {
    out.writeln("    '$row',");
  }
  out.writeln('  ], ${p.startCol}, ${p.startRow}, ${s.parSeconds}${s.isHex ? ', hex: true' : ''}),');
  return (
    code: out.toString(),
    shapes: {
      for (var v = 0; v < 4; v++) varyBoard(p.toRows(), p.startCol, p.startRow, v, hex: s.isHex).$1.join('/'),
    },
  );
}
