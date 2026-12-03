import 'dart:math' as math;

/// Pure match-3 rules (no Flutter): 8 columns x 9 rows, 6 tile kinds.
/// Score = 1 point per cleared tile + 2 per extra cascade step, so the
/// shared economy (1 coin per 15 points, daily cap) stays comparable to Snake.
class Match3Engine {
  Match3Engine({int? seed, this.cols = 8, this.rows = 9, this.kinds = 6, this.startMoves = 20})
      : _rnd = math.Random(seed) {
    reset();
  }

  final int cols, rows, kinds, startMoves;
  final math.Random _rnd;
  late List<List<int>> grid; // grid[row][col], -1 = empty
  int score = 0;
  int moves = 0;

  /// Target score for the goal bar.
  int get goal => 60;

  bool get over => moves <= 0;

  void reset() {
    score = 0;
    moves = startMoves;
    do {
      grid = List.generate(rows, (_) => List.generate(cols, (_) => _rnd.nextInt(kinds)));
      // remove accidental starting matches
      while (findMatches().isNotEmpty) {
        for (final c in findMatches()) {
          grid[c.$1][c.$2] = _rnd.nextInt(kinds);
        }
      }
    } while (!hasMove());
  }

  /// All cells that are part of a run of 3+ (row, col).
  Set<(int, int)> findMatches() {
    final out = <(int, int)>{};
    for (var r = 0; r < rows; r++) {
      var run = 1;
      for (var c = 1; c <= cols; c++) {
        if (c < cols && grid[r][c] != -1 && grid[r][c] == grid[r][c - 1]) {
          run++;
        } else {
          if (run >= 3) for (var k = 1; k <= run; k++) out.add((r, c - k));
          run = 1;
        }
      }
    }
    for (var c = 0; c < cols; c++) {
      var run = 1;
      for (var r = 1; r <= rows; r++) {
        if (r < rows && grid[r][c] != -1 && grid[r][c] == grid[r - 1][c]) {
          run++;
        } else {
          if (run >= 3) for (var k = 1; k <= run; k++) out.add((r - k, c));
          run = 1;
        }
      }
    }
    return out;
  }

  bool _adjacent((int, int) a, (int, int) b) => (a.$1 - b.$1).abs() + (a.$2 - b.$2).abs() == 1;

  void _swap((int, int) a, (int, int) b) {
    final t = grid[a.$1][a.$2];
    grid[a.$1][a.$2] = grid[b.$1][b.$2];
    grid[b.$1][b.$2] = t;
  }

  bool hasMove() {
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        for (final d in [(0, 1), (1, 0)]) {
          final b = (r + d.$1, c + d.$2);
          if (b.$1 >= rows || b.$2 >= cols) continue;
          _swap((r, c), b);
          final m = findMatches().isNotEmpty;
          _swap((r, c), b);
          if (m) return true;
        }
      }
    }
    return false;
  }

  /// Try to swap two adjacent cells. Returns the list of cascade steps
  /// (cells cleared per step) or null when the swap is not allowed (not
  /// adjacent, no match, or no moves left). A rejected swap costs no move.
  List<Set<(int, int)>>? trySwap((int, int) a, (int, int) b) {
    if (over || !_adjacent(a, b)) return null;
    _swap(a, b);
    if (findMatches().isEmpty) {
      _swap(a, b);
      return null;
    }
    moves--;
    final steps = <Set<(int, int)>>[];
    var step = 0;
    while (true) {
      final m = findMatches();
      if (m.isEmpty) break;
      steps.add(m);
      score += m.length + (step > 0 ? 2 * step : 0);
      for (final c in m) {
        grid[c.$1][c.$2] = -1;
      }
      _gravityAndRefill();
      step++;
    }
    if (!over && !hasMove()) _shuffle();
    return steps;
  }

  void _gravityAndRefill() {
    for (var c = 0; c < cols; c++) {
      var w = rows - 1;
      for (var r = rows - 1; r >= 0; r--) {
        if (grid[r][c] != -1) {
          grid[w][c] = grid[r][c];
          if (w != r) grid[r][c] = -1;
          w--;
        }
      }
      for (var r = w; r >= 0; r--) {
        grid[r][c] = _rnd.nextInt(kinds);
      }
    }
  }

  void _shuffle() {
    var guard = 0;
    do {
      final flat = [for (final row in grid) ...row]..shuffle(_rnd);
      for (var r = 0; r < rows; r++) {
        for (var c = 0; c < cols; c++) {
          grid[r][c] = flat[r * cols + c];
        }
      }
      guard++;
    } while ((findMatches().isNotEmpty || !hasMove()) && guard < 50);
  }
}
