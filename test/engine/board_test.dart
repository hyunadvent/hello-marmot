import 'package:flutter_test/flutter_test.dart';
import 'package:hello_marmot/game/engine/board.dart';

void main() {
  test('이웃은 판 밖을 뺀 8칸', () {
    final l = BoardLayout(4, 3);
    expect(l.neighbors[0].toSet(), {1, 4, 5});
    expect(l.neighbors[l.index(1, 1)].length, 8);
    expect(l.neighbors[l.index(3, 2)].toSet(), {l.index(2, 1), l.index(3, 1), l.index(2, 2)});
    expect(l.colOf(7), 3);
    expect(l.rowOf(7), 1);
  });

  test('행 문자열로 판을 만들고 킁킁 숫자·구성·무게 합', () {
    final p = Puzzle.fromRows(['0000', '0230', '0001'], startCol: 0, startRow: 0, parSeconds: 90);
    expect(p.cols, 4);
    expect(p.rows, 3);
    expect(p.sniff(0), 2);
    expect(p.sniff(p.layout.index(3, 1)), 3 + 1);
    expect(p.sniff(p.layout.index(2, 2)), 2 + 3 + 1);
    expect(p.totalWeight, 6);
    final c = p.composition;
    expect([c.small, c.medium, c.large], [1, 1, 1]);
    expect(c.totalWeight, 6);
    expect(p.toRows(), ['0000', '0230', '0001']);
    expect(p.startZoneSafe, isFalse);
    expect(p.kindAt(0), CellKind.grass);
  });

  test('잘못된 판은 거절', () {
    expect(() => Puzzle.fromRows(['00', '000'], startCol: 0, startRow: 0), throwsArgumentError);
    expect(() => Puzzle.fromRows(['04'], startCol: 0, startRow: 0), throwsArgumentError);
  });
}
