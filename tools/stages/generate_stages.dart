// 스테이지 판(1~20 네모, 21 육각형)을 미리 생성해 lib/game/engine/stage_data.dart 로 저장한다.
//
// 실행: dart run tools/stages/generate_stages.dart
// 판마다 시드를 바꿔 후보 여러 개를 만들고(모두 풀이 검사기 통과), 그 판에 정한
// 추리 수준(_tierRule)에 맞는 후보 중 추리 단계 수가 목표(_targetSteps)에 가장 가까운 판을 고른다.
// - 숫자 이어 보기(chain)까지만: 1~8판, 그리고 중간 마멋이 처음 나오는 11~12판
// - 가정 검사(contradiction)도 되는 판: 9·13·15판
// - 가정 검사가 꼭 필요한 판: 10·14·16~20판
// - 육각형 판(21~)은 한가운데가 시작 칸이고, 숫자 이어 보기(chain)까지만
// - 소구역 전수 조사(exhaustive)가 필요한 판은 사람이 풀기 너무 어려워 쓰지 않는다.
import 'dart:io';
import 'dart:math';

import 'package:hello_marmot/game/engine/generator.dart';
import 'package:hello_marmot/game/engine/solver.dart';
import 'package:hello_marmot/game/engine/stages.dart';

const candidatesPerStage = 60;

enum _Rule { chainOnly, either, needContradiction }

_Rule _tierRule(int stage) {
  if (stageSpecs[stage - 1].isHex || stage <= 8 || stage == 11 || stage == 12) return _Rule.chainOnly;
  if (stage == 9 || stage == 13 || stage == 15) return _Rule.either;
  return _Rule.needContradiction;
}

/// 판마다 목표 추리 단계 수(한 번에 여는 묶음 수). 같은 판 크기 안에서 차근차근 는다.
const _targetSteps = <int>[0, 2, 3, 4, 5, 4, 5, 6, 5, 6, 7, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 5];

bool _fits(_Rule rule, DeductionTier tier) => switch (rule) {
      _Rule.chainOnly => tier.index <= DeductionTier.chain.index,
      _Rule.either => tier.index <= DeductionTier.contradiction.index,
      _Rule.needContradiction => tier == DeductionTier.contradiction,
    };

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
    var bestScore = double.negativeInfinity;
    final rnd = Random(1000 + s.stage);
    for (var k = 0; k < candidatesPerStage; k++) {
      // 시작 칸: 가장자리에서 한 칸 이상 안쪽, 가운데 쪽으로.
      final sc = s.isHex ? s.hexRadius : 1 + rnd.nextInt(s.cols - 2);
      final sr = s.isHex ? s.hexRadius : 1 + rnd.nextInt(s.rows - 2);
      final r = generatePuzzle(GenerateRequest(
        cols: s.cols, rows: s.rows, small: s.small, medium: s.medium, large: s.large,
        startCol: sc, startRow: sr, seed: s.stage * 1000 + k, parSeconds: s.parSeconds,
        hexRadius: s.hexRadius,
      ));
      final tier = r.report.hardestTier;
      if (!_fits(_tierRule(s.stage), tier)) continue;
      // 점수: 목표 단계 수에 가까울수록 높다.
      final score = -(r.report.steps - _targetSteps[s.stage]).abs().toDouble();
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
    final shape = s.isHex ? '육각형 ${p.layout.length}칸' : '${s.cols}×${s.rows}';
    out.writeln('  // 스테이지 ${s.stage}: $shape, 작은:중간:큰 = $c, 기준 ${s.parSeconds}초, '
        '추리 단계 ${check.steps}, 가장 어려운 추리 ${check.hardestTier.name}');
    out.writeln('  StoredBoard(${s.stage}, [');
    for (final row in p.toRows()) {
      out.writeln("    '$row',");
    }
    out.writeln('  ], ${p.startCol}, ${p.startRow}, ${s.parSeconds}${s.isHex ? ', hex: true' : ''}),');
  }
  out.writeln('];');
  File('lib/game/engine/stage_data.dart').writeAsStringSync(out.toString());
  stdout.writeln('저장: lib/game/engine/stage_data.dart');
}
