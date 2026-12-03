import 'package:drama_now/presentation/match3/match3_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('new board has no matches and at least one move', () {
    for (var s = 0; s < 20; s++) {
      final e = Match3Engine(seed: s);
      expect(e.findRuns(), isEmpty);
      expect(e.hasMove(), true);
      expect(e.rows, 9);
      expect(e.cols, 8);
    }
  });

  test('invalid swap costs no move and is reverted', () {
    final e = Match3Engine(seed: 1);
    final before = [for (final r in e.grid) [...r]];
    // find a non-matching swap
    for (var r = 0; r < e.rows; r++) {
      for (var c = 0; c < e.cols - 1; c++) {
        final snapshot = [for (final row in e.grid) [...row]];
        final res = e.trySwap((r, c), (r, c + 1));
        if (res == null) {
          expect(e.grid, snapshot);
          expect(e.moves, e.startMoves);
          return;
        } else {
          e.grid = before.map((x) => [...x]).toList();
          e.moves = e.startMoves;
          e.score = 0;
        }
      }
    }
  });

  test('valid swap scores, spends a move and leaves a settled board', () {
    final e = Match3Engine(seed: 3);
    (int, int)? a, b;
    outer:
    for (var r = 0; r < e.rows; r++) {
      for (var c = 0; c < e.cols - 1; c++) {
        final x = e.grid[r][c];
        e.grid[r][c] = e.grid[r][c + 1];
        e.grid[r][c + 1] = x;
        final m = e.findRuns().isNotEmpty;
        e.grid[r][c + 1] = e.grid[r][c];
        e.grid[r][c] = x;
        if (m) { a = (r, c); b = (r, c + 1); break outer; }
      }
    }
    expect(a, isNotNull);
    final steps = e.trySwap(a!, b!);
    expect(steps, isNotNull);
    expect(steps, isNotEmpty, reason: 'a valid swap reports its steps');
    expect(steps!.first.cleared, isNotEmpty);
    expect(e.score, greaterThanOrEqualTo(3));
    expect(e.moves, e.startMoves - 1);
    expect(e.findRuns(), isEmpty);
    expect(e.grid.every((r) => r.every((v) => v >= 0)), true);
  });
}
