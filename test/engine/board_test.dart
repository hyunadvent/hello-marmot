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

  group('육각형 판', () {
    final l = BoardLayout.hex(5);

    test('칸 번호와 자리가 서로 맞는다', () {
      expect(l.length, 19);
      for (var i = 0; i < l.length; i++) {
        expect(l.index(l.colOf(i), l.rowOf(i)), i);
      }
      expect([l.contains(2, 0), l.contains(3, 0), l.contains(4, 2)], [true, false, true]);
      expect([l.leftOf(0), l.leftOf(3), l.leftOf(7), l.topOf(0)], [1, 0.5, 0, 0]);
    });

    test('이웃은 화면에서 맞닿은 칸과 정확히 같다(거리 1, 안쪽 6개)', () {
      for (var a = 0; a < l.length; a++) {
        expect(l.neighbors[a].toSet(), {
          for (var b = 0; b < l.length; b++)
            if (a != b && (l.distance(a, b) - 1).abs() < 1e-9) b,
        }, reason: '칸 $a');
      }
      expect(l.neighbors[9].length, 6);
      expect(l.neighbors[0].length, 3); // 큰 육각형의 꼭짓점
      expect(l.neighbors[1].length, 4); // 변
    });

    test('가운데를 지나는 세 방향이 모두 5칸이고, 큰 모양도 육각형이다', () {
      // 큰 육각형의 꼭짓점 여섯 칸은 가운데에서 모두 같은 거리다.
      for (final corner in [0, 2, 7, 11, 16, 18]) {
        expect(l.distance(9, corner), closeTo(2, 1e-9));
      }
    });

    for (final (size, rows) in const [
      (6, [3, 4, 5, 6, 5, 4]),
      (7, [4, 5, 6, 7, 6, 5, 4]),
      (8, [4, 5, 6, 7, 8, 7, 6, 5]),
    ]) {
      test('크기 $size: 세 방향 모두 가장 긴 줄이 $size칸이다', () {
        final l = BoardLayout.hex(size);
        expect([for (var r = 0; r < l.rows; r++) l.rowLength(r)], rows);
        for (var a = 0; a < l.length; a++) {
          expect(l.index(l.colOf(a), l.rowOf(a)), a);
          expect(l.neighbors[a].toSet(), {
            for (var b = 0; b < l.length; b++)
              if (a != b && (l.distance(a, b) - 1).abs() < 1e-9) b,
          }, reason: '칸 $a');
        }
        // 한 방향으로 맞닿아 이어지는 가장 긴 줄의 칸 수.
        const h = 0.8660254037844386;
        for (final (dx, dy) in const [(1.0, 0.0), (0.5, h), (-0.5, h)]) {
          var longest = 0;
          for (var a = 0; a < l.length; a++) {
            var n = 1;
            for (var c = a; ; n++) {
              final next = l.neighbors[c].where(
                (b) => (l.leftOf(b) - l.leftOf(c) - dx).abs() < 1e-6 && (l.topOf(b) - l.topOf(c) - dy).abs() < 1e-6,
              );
              if (next.isEmpty) break;
              c = next.first;
            }
            if (n > longest) longest = n;
          }
          expect(longest, size, reason: '방향 $dx,$dy');
        }
      });
    }

    test('행 문자열로 만들고 되돌린다', () {
      const rows = ['101', '1000', '00001', '1000', '000'];
      final p = Puzzle.fromRows(rows, startCol: 2, startRow: 2, hex: true);
      expect(p.toRows(), rows);
      expect(p.start, 9);
      expect(p.sniff(4), 2 + 0); // 위의 0·1번 칸, 옆 3번 칸 가운데 마멋 둘
      expect(
        () => Puzzle.fromRows(['11', '1000', '00001', '1000', '000'], startCol: 2, startRow: 2, hex: true),
        throwsArgumentError,
      );
    });
  });
}
