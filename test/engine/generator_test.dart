import 'package:flutter_test/flutter_test.dart';
import 'package:hello_marmot/game/engine/engine.dart';
import 'package:hello_marmot/game/game_contract.dart';

void main() {
  test('같은 요청·시드면 같은 판', () {
    const req = GenerateRequest(cols: 9, rows: 10, small: 6, medium: 4, large: 1, startCol: 4, startRow: 5, seed: 9);
    expect(generatePuzzle(req).puzzle.weights, generatePuzzle(req).puzzle.weights);
  });

  test('구석 시작 칸도 된다', () {
    final p = generateEndlessPuzzle(
        const GenerateRequest(cols: 8, rows: 8, small: 6, medium: 2, large: 0, startCol: 0, startRow: 0, seed: 1));
    expect(p.start, 0);
    expect(p.startZoneSafe, isTrue);
    expect(isNoGuessSolvable(p), isTrue);
  });

  for (final d in Difficulty.values) {
    test('${d.label}: 시드 여러 개가 모두 조건을 지키고 검사기를 통과한다', () {
      final sw = Stopwatch()..start();
      for (var seed = 0; seed < 6; seed++) {
        final req = endlessRequest(d, startCol: (seed * 3) % d.cols, startRow: (seed * 5) % d.rows, seed: seed);
        final r = generatePuzzle(req);
        final p = r.puzzle;
        expect([p.cols, p.rows], [d.cols, d.rows]);
        final c = p.composition;
        expect([c.small, c.medium, c.large], [d.small, d.medium, d.large]);
        expect(p.startZoneSafe, isTrue);
        expect(p.start, p.layout.index(req.startCol, req.startRow));
        expect(solvePuzzle(p).solved, isTrue);
        expect(p.parSeconds, endlessParSeconds(d));
      }
      // 큰 숲도 6판이 실용 시간 안(테스트 환경 넉넉히 30초).
      expect(sw.elapsed.inSeconds, lessThan(30));
    });
  }

  test('마멋이 너무 많으면 ArgumentError', () {
    expect(
      () => generatePuzzle(const GenerateRequest(cols: 4, rows: 4, small: 8, medium: 0, large: 0, startCol: 1, startRow: 1)),
      throwsArgumentError,
    );
  });
}
