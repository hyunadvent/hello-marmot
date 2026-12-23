// 스테이지 판(1~100)을 미리 생성해 lib/game/engine/stage_data.dart 로 저장한다.
//
// 실행: dart run tools/stages/generate_stages.dart [처음 끝]
// 판마다 시드를 바꿔 후보 여러 개를 만들고(모두 풀이 검사기 통과), 그 판에 정한
// 추리 수준(_tierRule)에 맞는 후보 중 추리 단계 수가 목표(_targetSteps)에 가장 가까운 판을 고른다.
// - 숫자 이어 보기(chain)까지만: 1~8판, 그리고 중간 마멋이 처음 나오는 11~12판
// - 가정 검사(contradiction)도 되는 판: 9·13·15판
// - 가정 검사가 꼭 필요한 판: 10·14·16~20판
// - 육각형 판(21~40)은 묶음(21·26·31·36부터 다섯 판씩)마다 앞의 두세 판은 숫자 이어 보기(chain)까지만,
//   뒤 판은 가정 검사가 꼭 필요하다. 21판만 한가운데에서 시작한다.
// - 41판부터(네모·육각형을 다섯 판쯤씩 번갈아)는 묶음의 앞 한두 판만 쉽게 두고 뒤는 가정 검사가 꼭 필요하다.
// - 소구역 전수 조사(exhaustive)가 필요한 판은 사람이 풀기 너무 어려워 쓰지 않는다.
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:hello_marmot/game/engine/board.dart';
import 'package:hello_marmot/game/engine/generator.dart';
import 'package:hello_marmot/game/engine/solver.dart';
import 'package:hello_marmot/game/engine/stages.dart';

const candidatesPerStage = 60;

/// 육각형 판은 작아서 금방 만들어지니 후보를 넉넉히 본다.
const candidatesPerHexStage = 1200;

/// 41판부터의 네모 판은 커서 한 판 만드는 데 오래 걸린다. 목표에 꼭 맞는 판이 나오면 바로 멈춘다.
const candidatesPerBigStage = 400;

/// 41판부터 묶음의 첫 판.
const _groups = [41, 46, 51, 56, 61, 66, 71, 76, 81, 86, 90, 95];

enum _Rule { chainOnly, either, needContradiction }

_Rule _tierRule(int stage) {
  if (stage > 40) {
    final at = stage - _groups.lastWhere((g) => g <= stage);
    // 새 규칙을 배우는 묶음과 짝꿍 판은 숫자 이어 보기 위주로 편하게.
    if (rulesOf(stage).pairs) return at < 3 ? _Rule.chainOnly : _Rule.either;
    if (stage < 46 || (stage > 80 && stage < 86)) return at < 2 ? _Rule.chainOnly : _Rule.either;
    if (stageSpecs[stage - 1].isHex) return at < 2 ? _Rule.chainOnly : _Rule.needContradiction;
    if (at == 0) return stage < 61 ? _Rule.chainOnly : _Rule.either;
    return at == 1 ? _Rule.either : _Rule.needContradiction;
  }
  if (stageSpecs[stage - 1].isHex) return (stage - 21) % 5 < 3 ? _Rule.chainOnly : _Rule.needContradiction;
  if (stage <= 8 || stage == 11 || stage == 12) return _Rule.chainOnly;
  if (stage == 9 || stage == 13 || stage == 15) return _Rule.either;
  return _Rule.needContradiction;
}

/// 판마다 목표 추리 단계 수(한 번에 여는 묶음 수). 같은 판 크기 안에서 차근차근 는다.
const _targetSteps = <int>[
  0, 2, 3, 4, 5, 4, 5, 6, 5, 6, 7, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11,
  5, 5, 6, 5, 6, // 21~25
  5, 6, 7, 7, 8, // 26~30
  5, 6, 7, 7, 8, // 31~35
  6, 7, 7, 7, 8, // 36~40
  6, 7, 8, 8, 9, // 41~45 네모(냇물)
  6, 7, 7, 8, 8, // 46~50 육각형
  8, 9, 10, 11, 12, // 51~55 네모
  6, 7, 7, 8, 8, // 56~60 육각형
  5, 6, 7, 8, 9, // 61~65 네모(짝꿍)
  5, 5, 6, 7, 7, // 66~70 육각형(짝꿍)
  9, 10, 10, 11, 12, // 71~75 네모
  7, 8, 8, 9, 10, // 76~80 육각형
  7, 9, 10, 11, 12, // 81~85 네모(안개)
  7, 8, 9, 9, // 86~89 육각형(안개)
  9, 10, 11, 11, 12, // 90~94 네모
  7, 8, 8, 9, 9, 10, // 95~100 육각형
];

bool _fits(_Rule rule, DeductionTier tier) => switch (rule) {
  _Rule.chainOnly => tier.index <= DeductionTier.chain.index,
  _Rule.either => tier.index <= DeductionTier.contradiction.index,
  _Rule.needContradiction => tier == DeductionTier.contradiction,
};

/// 새 규칙 판은 물길·짝 자리가 나쁘면 끝내 안 풀리므로, 조금 해 보고 안 되면 다음 씨앗으로 넘어간다.
const restartsWithRules = 6;

Future<void> main(List<String> args) async {
  // 인자(예: 41 100)를 주면 그 범위만 새로 만들고 나머지는 지금 파일의 것을 그대로 둔다.
  final file = File('lib/game/engine/stage_data.dart');
  final from = args.isEmpty ? 1 : int.parse(args[0]);
  final to = args.length < 2 ? (args.isEmpty ? stageSpecs.length : from) : int.parse(args[1]);
  final old =
      args.isEmpty ? const <String>[] : file.readAsStringSync().split(RegExp(r'(?=  // 스테이지 \d+:)')).skip(1).toList();
  // 판마다 씨앗이 따로라 동시에 만들어도 결과가 같다.
  final done = [for (var i = 0; i < stageSpecs.length; i++) i < old.length ? old[i].replaceAll('\n];\n', '\n') : ''];
  var next = from - 1;
  Future<void> worker() async {
    while (next < to) {
      final i = next++;
      final (code, log) = await Isolate.run(() => _makeStage(stageSpecs[i]));
      done[i] = code;
      stdout.writeln(log);
    }
  }

  await Future.wait([for (var k = 0; k < max(1, Platform.numberOfProcessors ~/ 2); k++) worker()]);
  final out =
      StringBuffer()
        ..writeln('// 생성 파일: tools/stages/generate_stages.dart 가 만든다. 손으로 고치지 않는다.')
        ..writeln('// 모든 판은 풀이 검사기(solvePuzzle)로 찍기 없이 풀림을 확인했다.')
        ..writeln("import 'stages.dart';")
        ..writeln()
        ..writeln('const List<StoredBoard> storedStages = [');
  done.forEach(out.write);
  out.writeln('];');
  file.writeAsStringSync(out.toString());
  stdout.writeln('저장: lib/game/engine/stage_data.dart');
}

/// 판 하나를 골라 (코드, 기록 한 줄)로 돌려준다.
(String, String) _makeStage(StageSpec s) {
  final rules = rulesOf(s.stage);
  final out = StringBuffer();
  final sw = Stopwatch()..start();
  GenerateResult? best;
  var bestScore = double.negativeInfinity;
  final rnd = Random(1000 + s.stage);
  final shape = s.isHex ? BoardLayout.hex(s.hexSize) : null;
  final many = s.isHex && s.stage > 21;
  for (
    var k = 0;
    k <
        (many
            ? candidatesPerHexStage
            : s.stage > 40
            ? candidatesPerBigStage
            : candidatesPerStage);
    k++
  ) {
    // 시작 칸: 가장자리에서 한 칸 이상 안쪽, 가운데 쪽으로.
    final int sc, sr;
    if (shape != null) {
      // 큰 육각형의 꼭짓점(이웃 3칸)만 빼고 어디서나 시작한다.
      final able = [
        for (var i = 0; i < shape.length; i++)
          if (shape.neighbors[i].length > 3) i,
      ];
      final at = many ? able[rnd.nextInt(able.length)] : shape.length ~/ 2;
      (sc, sr) = (shape.colOf(at), shape.rowOf(at));
    } else {
      sc = 1 + rnd.nextInt(s.cols - 2);
      sr = 1 + rnd.nextInt(s.rows - 2);
    }
    final GenerateResult r;
    try {
      r = generatePuzzle(
        GenerateRequest(
          cols: s.cols,
          rows: s.rows,
          small: s.small,
          medium: s.medium,
          large: s.large,
          startCol: sc,
          startRow: sr,
          seed: s.stage * 1000 + k,
          parSeconds: s.parSeconds,
          hexSize: s.hexSize,
          rules: rules,
          maxRestarts: rules.isPlain ? 400 : restartsWithRules,
        ),
      );
    } on StateError {
      continue; // 이 씨앗으로는 못 만들었다. 다음 후보로.
    }
    final tier = r.report.hardestTier;
    if (!_fits(_tierRule(s.stage), tier)) continue;
    // 점수: 목표 단계 수에 가까울수록 높다.
    final score = -(r.report.steps - _targetSteps[s.stage]).abs().toDouble();
    if (score > bestScore) {
      bestScore = score;
      best = r;
      if (score == 0) break; // 목표에 꼭 맞으면 더 볼 필요가 없다(먼저 나온 판을 고르므로 결과는 같다).
    }
  }
  if (best == null) throw StateError('스테이지 ${s.stage}: 조건에 맞는 판이 없습니다');
  final p = best.puzzle;
  // 다시 확인.
  final check = solvePuzzle(p);
  if (!check.solved || !p.startZoneSafe) throw StateError('스테이지 ${s.stage}: 검사 실패');
  final c = p.composition;
  if (c.small != s.small || c.medium != s.medium || c.large != s.large) throw StateError('구성 불일치');
  final log =
      ('스테이지 ${s.stage}: ${s.cols}×${s.rows} $c 시작(${p.startCol},${p.startRow}) '
          '단계 ${check.steps} 추리 ${check.hardestTier.name} ${sw.elapsedMilliseconds}ms');
  final size = s.isHex ? '육각형 크기 ${s.hexSize}(${p.layout.length}칸)' : '${s.cols}×${s.rows}';
  out.writeln(
    '  // 스테이지 ${s.stage}: $size, 작은:중간:큰 = $c, 기준 ${s.parSeconds}초, '
    '추리 단계 ${check.steps}, 가장 어려운 추리 ${check.hardestTier.name}',
  );
  out.writeln('  StoredBoard(${s.stage}, [');
  for (final row in p.toRows()) {
    out.writeln("    '$row',");
  }
  final more = [
    if (s.isHex) 'hex: true',
    if (p.layout.stream.isNotEmpty) 'stream: ${p.layout.stream}',
    if (p.fog.isNotEmpty) 'fog: ${p.fog}',
    if (p.pairs) 'pairs: true',
  ];
  out.writeln('  ], ${[p.startCol, p.startRow, s.parSeconds, ...more].join(', ')}),');
  return (out.toString(), log);
}
