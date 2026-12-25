// 스테이지 판(1~100)을 미리 생성해 lib/game/engine/stage_data.dart 로 저장한다.
//
// 실행: dart run tools/stages/generate_stages.dart [처음 끝]
// 판마다 시드를 바꿔 후보 여러 개를 만들고(모두 풀이 검사기 통과), 그 판에 정한
// 추리 수준(_tierRule)에 맞는 후보 중 추리 단계 수가 목표(_targetSteps)에 가장 가까운 판을 고른다.
// - 새 모양·규칙·덩치를 처음 만나는 판과 묶음(열 판)의 앞쪽은 숫자 이어 보기(chain)까지만,
//   뒤쪽은 가정 검사(contradiction)가 꼭 필요하다.
// - 소구역 전수 조사(exhaustive)가 필요한 판은 사람이 풀기 너무 어려워 쓰지 않는다.
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:hello_marmot/game/engine/board.dart';
import 'package:hello_marmot/game/engine/generator.dart';
import 'package:hello_marmot/game/engine/solver.dart';
import 'package:hello_marmot/game/engine/stages.dart';

/// 네모 판의 후보 수. 큰 판은 만드는 데 오래 걸린다. 목표에 꼭 맞는 판이 나오면 바로 멈춘다.
const candidatesPerStage = 400;

/// 육각형 판은 작아서 금방 만들어지니 후보를 넉넉히 본다.
const candidatesPerHexStage = 1200;

enum _Rule { chainOnly, either, needContradiction }

/// 판마다 정한 추리 수준. c 숫자 이어 보기까지만 · e 가정 검사도 됨 · n 가정 검사가 꼭 필요함.
const _tiers =
    'ccccccccec' // 1~10
    'ecencnennn' // 11~20
    'cenennnnnn' // 21~30
    'cceenennnn' // 31~40
    'cenennnnnn' // 41~50
    'eennnnnnnn' // 51~60
    'ccecnenene' // 61~70
    'eennennenn' // 71~80
    'ceneeeneee' // 81~90
    'eenennnnen'; // 91~100

_Rule _tierRule(int stage) => switch (_tiers[stage - 1]) {
  'c' => _Rule.chainOnly,
  'e' => _Rule.either,
  _ => _Rule.needContradiction,
};

/// 판마다 목표 추리 단계 수(한 번에 여는 묶음 수). 묶음 안의 같은 종류끼리는 차근차근 는다.
const _targetSteps = <int>[
  2, 3, 4, 3, 5, 4, 4, 6, 5, 5, // 1~10
  7, 5, 6, 8, 5, 6, 7, 9, 6, 10, // 11~20
  5, 7, 9, 6, 7, 8, 10, 7, 8, 10, // 21~30
  6, 5, 7, 6, 9, 7, 9, 7, 8, 11, // 31~40
  7, 7, 10, 7, 9, 8, 11, 8, 10, 9, // 41~50
  8, 7, 8, 9, 11, 8, 9, 11, 12, 10, // 51~60
  5, 6, 7, 5, 9, 7, 8, 6, 11, 8, // 61~70
  10, 7, 10, 9, 8, 9, 12, 8, 12, 10, // 71~80
  7, 8, 9, 7, 9, 8, 9, 11, 8, 11, // 81~90
  9, 8, 10, 9, 9, 12, 9, 12, 8, 11, // 91~100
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
  final old = file.readAsStringSync().split(RegExp(r'(?=  // 스테이지 \d+:)')).skip(1).toList();
  // 판마다 씨앗이 따로라 동시에 만들어도 결과가 같다.
  final done = [for (var i = 0; i < stageSpecs.length; i++) i < old.length ? old[i].replaceAll('\n];\n', '\n') : ''];
  var next = from - 1;
  Future<void> worker() async {
    while (next < to) {
      final i = next++;
      try {
        final (code, log) = await Isolate.run(() => _makeStage(stageSpecs[i]));
        done[i] = code;
        stdout.writeln(log);
      } on StateError catch (e) {
        // 한 판이 안 돼도 나머지는 저장한다. 그 판은 예전 것이 남으니 조건을 고쳐 그 번호만 다시 만든다.
        stdout.writeln('실패: ${e.message}');
        exitCode = 1;
      }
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
  for (var k = 0; k < (s.isHex ? candidatesPerHexStage : candidatesPerStage); k++) {
    // 시작 칸: 가장자리에서 한 칸 이상 안쪽, 가운데 쪽으로.
    final int sc, sr;
    if (shape != null) {
      // 큰 육각형의 꼭짓점(이웃 3칸)만 빼고 어디서나 시작한다.
      final able = [
        for (var i = 0; i < shape.length; i++)
          if (shape.neighbors[i].length > 3) i,
      ];
      // 처음 만나는 육각형 판만 한가운데에서 시작한다.
      final at = isFirstHexStage(s.stage) ? shape.length ~/ 2 : able[rnd.nextInt(able.length)];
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
    final score = -(r.report.steps - _targetSteps[s.stage - 1]).abs().toDouble();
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
