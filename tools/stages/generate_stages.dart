// 스테이지 1~20판을 미리 생성해 lib/game/engine/stage_data.dart 로 저장한다.
//
// 실행: dart run tools/stages/generate_stages.dart
// 판마다 시드를 바꿔 후보 여러 개를 만들고(모두 풀이 검사기 통과), 그중 추리 단계가
// 많고(너무 한 번에 열리지 않고) 난이도에 맞는 추리 수준인 판을 고른다.
// 1~3판은 경계 전파(숫자 이어 보기)만으로 풀리는 판만 쓴다.
import 'dart:io';
import 'dart:math';

import 'package:hello_marmot/game/engine/generator.dart';
import 'package:hello_marmot/game/engine/solver.dart';
import 'package:hello_marmot/game/engine/stages.dart';

const candidatesPerStage = 40;

void main() {
  final out = StringBuffer()
    ..writeln('// 생성 파일: tools/stages/generate_stages.dart 가 만든다. 손으로 고치지 않는다.')
    ..writeln('// 모든 판은 풀이 검사기(solvePuzzle)로 찍기 없이 풀림을 확인했다.')
    ..writeln("import 'stages.dart';")
    ..writeln()
    ..writeln('const List<StoredBoard> storedStages = [');
  for (final s in stageSpecs) {
    final sw = Stopwatch()..start();
    GenerateResult? best;
    var bestScore = -1.0;
    final rnd = Random(1000 + s.stage);
    for (var k = 0; k < candidatesPerStage; k++) {
      // 시작 칸: 가장자리에서 한 칸 이상 안쪽, 가운데 쪽으로.
      final sc = 1 + rnd.nextInt(s.cols - 2);
      final sr = 1 + rnd.nextInt(s.rows - 2);
      final r = generatePuzzle(GenerateRequest(
        cols: s.cols, rows: s.rows, small: s.small, medium: s.medium, large: s.large,
        startCol: sc, startRow: sr, seed: s.stage * 1000 + k, parSeconds: s.parSeconds,
      ));
      final tier = r.report.hardestTier;
      if (s.stage <= 3 && tier != DeductionTier.chain) continue;
      // 점수: 추리 단계 수 + 어려운 추리 가산(뒤 판일수록).
      var score = r.report.steps.toDouble();
      if (s.stage >= 6 && tier.index >= DeductionTier.contradiction.index) score += 3;
      if (score > bestScore) {
        bestScore = score;
        best = r;
      }
    }
    if (best == null) throw StateError('스테이지 ${s.stage}: 조건에 맞는 판이 없습니다');
    final p = best.puzzle;
    // 다시 확인.
    final check = solvePuzzle(p);
    if (!check.solved || !p.startZoneSafe) throw StateError('스테이지 ${s.stage}: 검사 실패');
    final c = p.composition;
    if (c.small != s.small || c.medium != s.medium || c.large != s.large) throw StateError('구성 불일치');
    stdout.writeln('스테이지 ${s.stage}: ${s.cols}×${s.rows} $c 시작(${p.startCol},${p.startRow}) '
        '단계 ${check.steps} 추리 ${check.hardestTier.name} ${sw.elapsedMilliseconds}ms');
    out.writeln('  // 스테이지 ${s.stage}: ${s.cols}×${s.rows}, 작은:중간:큰 = $c, 기준 ${s.parSeconds}초, '
        '추리 단계 ${check.steps}, 가장 어려운 추리 ${check.hardestTier.name}');
    out.writeln('  StoredBoard(${s.stage}, [');
    for (final row in p.toRows()) {
      out.writeln("    '$row',");
    }
    out.writeln('  ], ${p.startCol}, ${p.startRow}, ${s.parSeconds}),');
  }
  out.writeln('];');
  File('lib/game/engine/stage_data.dart').writeAsStringSync(out.toString());
  stdout.writeln('저장: lib/game/engine/stage_data.dart');
}
