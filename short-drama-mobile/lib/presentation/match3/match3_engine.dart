import 'dart:math' as math;

/// Match-3 engine v2 (pure Dart, no Flutter): 8 columns x 9 rows, 6 tile
/// kinds plus special tiles. Tile encoding: value = kind | specialFlag.
///   kind = value & 7   (0..5 normal tiles, 7 = no kind, used by rainbow)
///   special = value & 0xF0  (0 none, 16 lineH, 32 lineV, 64 bomb, 128 rainbow)
/// Specials still carry a normal kind (except rainbow) and join matches.
/// Score = 1 per cleared tile + 2 per extra cascade step + 3 per chained
/// special, so the shared economy (1 coin per 15 points, daily cap) stays
/// comparable to Snake and to the v1 formula.
class Match3Engine {
  Match3Engine({int? seed, this.cols = 8, this.rows = 9, this.kinds = 4, this.startMoves = 20})
      : _rnd = math.Random(seed) {
    reset();
  }

  static const int specLineH = 16, specLineV = 32, specBomb = 64, specRainbow = 128;
  static int kindOf(int v) => v & 7;
  static int specialOf(int v) => v & 0xF0;
  static bool isSpecial(int v) => specialOf(v) != 0;

  final int cols, rows, kinds, startMoves;
  final math.Random _rnd;
  late List<List<int>> grid; // grid[row][col], -1 = empty
  int score = 0;
  int moves = 0;
  bool shuffledLastMove = false;

  bool get over => moves <= 0;

  void reset() {
    score = 0;
    moves = startMoves;
    shuffledLastMove = false;
    do {
      grid = List.generate(rows, (_) => List.generate(cols, (_) => _rnd.nextInt(kinds)));
      while (findRuns().isNotEmpty) {
        for (final run in findRuns()) {
          for (final c in run) {
            grid[c.$1][c.$2] = _rnd.nextInt(kinds);
          }
        }
      }
    } while (!hasMove());
  }

  /// A fresh board for the next level. The screen keeps score and level, so
  /// this only refills the grid and restores the move budget.
  void resetBoard() => reset();

  /// All runs of 3+ identical kinds, horizontal and vertical.
  List<List<(int, int)>> findRuns() {
    final runs = <List<(int, int)>>[];
    for (var r = 0; r < rows; r++) {
      var run = 1;
      for (var c = 1; c <= cols; c++) {
        final same = c < cols &&
            grid[r][c] != -1 &&
            kindOf(grid[r][c]) < kinds &&
            kindOf(grid[r][c]) == kindOf(grid[r][c - 1]);
        if (same) {
          run++;
        } else {
          if (run >= 3) runs.add([for (var k = 1; k <= run; k++) (r, c - k)]);
          run = 1;
        }
      }
    }
    for (var c = 0; c < cols; c++) {
      var run = 1;
      for (var r = 1; r <= rows; r++) {
        final same = r < rows &&
            grid[r][c] != -1 &&
            kindOf(grid[r][c]) < kinds &&
            kindOf(grid[r][c]) == kindOf(grid[r - 1][c]);
        if (same) {
          run++;
        } else {
          if (run >= 3) runs.add([for (var k = 1; k <= run; k++) (r - k, c)]);
          run = 1;
        }
      }
    }
    return runs;
  }

  bool _adjacent((int, int) a, (int, int) b) => (a.$1 - b.$1).abs() + (a.$2 - b.$2).abs() == 1;

  void _swap((int, int) a, (int, int) b) {
    final t = grid[a.$1][a.$2];
    grid[a.$1][a.$2] = grid[b.$1][b.$2];
    grid[b.$1][b.$2] = t;
  }

  bool hasMove() => hint() != null;

  /// First productive swap, or any special waiting to fire. Used for hints.
  ((int, int), (int, int))? hint() {
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final v = grid[r][c];
        if (v != -1 && isSpecial(v)) {
          for (final d in [(0, 1), (1, 0)]) {
            final b = (r + d.$1, c + d.$2);
            if (b.$1 < rows && b.$2 < cols && grid[b.$1][b.$2] != -1) return ((r, c), b);
          }
        }
        for (final d in [(0, 1), (1, 0)]) {
          final b = (r + d.$1, c + d.$2);
          if (b.$1 >= rows || b.$2 >= cols || grid[b.$1][b.$2] == -1) continue;
          _swap((r, c), b);
          final m = findRuns().isNotEmpty;
          _swap((r, c), b);
          if (m) return ((r, c), b);
        }
      }
    }
    return null;
  }

  /// Cells a special at (r, c) clears when it fires. Does not include itself.
  Set<(int, int)> _specialEffect(int r, int c, int v) {
    final out = <(int, int)>{};
    switch (specialOf(v)) {
      case specLineH:
        for (var cc = 0; cc < cols; cc++) out.add((r, cc));
      case specLineV:
        for (var rr = 0; rr < rows; rr++) out.add((rr, c));
      case specBomb:
        for (var rr = r - 1; rr <= r + 1; rr++) {
          for (var cc = c - 1; cc <= c + 1; cc++) {
            if (rr >= 0 && rr < rows && cc >= 0 && cc < cols) out.add((rr, cc));
          }
        }
      case specRainbow:
        // Rainbow fired by an explosion: wipe the most common kind.
        final counts = List<int>.filled(kinds, 0);
        for (final row in grid) {
          for (final v in row) {
            if (v != -1 && kindOf(v) < kinds) counts[kindOf(v)]++;
          }
        }
        var best = 0;
        for (var k = 1; k < kinds; k++) {
          if (counts[k] > counts[best]) best = k;
        }
        for (var rr = 0; rr < rows; rr++) {
          for (var cc = 0; cc < cols; cc++) {
            if (grid[rr][cc] != -1 && kindOf(grid[rr][cc]) == best) out.add((rr, cc));
          }
        }
    }
    out.remove((r, c));
    return out;
  }

  /// Expand a clear set by chain-firing every special inside it.
  /// Returns the expanded set; [fired] collects each special that went off
  /// with its tile value, so the UI can pick sounds and effects.
  Set<(int, int)> _expand(Set<(int, int)> base, Set<(int, int)> createdCells, Map<(int, int), int> fired) {
    final out = Set<(int, int)>.from(base);
    var changed = true;
    while (changed) {
      changed = false;
      for (final cell in out.toList()) {
        final v = grid[cell.$1][cell.$2];
        if (v == -1 || !isSpecial(v)) continue;
        if (createdCells.contains(cell) || fired.containsKey(cell)) continue;
        fired[cell] = v;
        out.addAll(_specialEffect(cell.$1, cell.$2, v));
        changed = true;
      }
    }
    return out;
  }

  /// One resolution step: clear [cleared], apply creations, gravity+refill.
  M3Step _resolve(Set<(int, int)> cleared, Map<(int, int), int> created, Map<(int, int), int> fired, int step) {
    final clearedValues = <(int, int), int>{for (final cell in cleared) cell: grid[cell.$1][cell.$2]};
    for (final cell in cleared) {
      grid[cell.$1][cell.$2] = -1;
    }
    created.forEach((cell, v) {
      grid[cell.$1][cell.$2] = v;
    });
    final gained = cleared.length + (step > 0 ? 2 * step : 0) + 3 * fired.length;
    score += gained;
    final falls = _gravityAndRefill();
    return M3Step(cleared: cleared, clearedValues: clearedValues, created: created, falls: falls, gained: gained, fired: fired);
  }

  /// Choose special creations from runs. Prefers the swapped cells.
  Map<(int, int), int> _creations(List<List<(int, int)>> runs, (int, int)? preferA, (int, int)? preferB, Set<(int, int)> cleared) {
    final created = <(int, int), int>{};
    final inRunH = <(int, int), List<(int, int)>>{};
    final inRunV = <(int, int), List<(int, int)>>{};
    // classify runs by orientation
    for (final run in runs) {
      final horizontal = run.length >= 2 && run[0].$1 == run[1].$1;
      for (final cell in run) {
        (horizontal ? inRunH : inRunV)[cell] = run;
      }
    }
    (int, int) pick(List<(int, int)> run) {
      if (preferA != null && run.contains(preferA)) return preferA;
      if (preferB != null && run.contains(preferB)) return preferB;
      return run[run.length ~/ 2];
    }

    // L / T intersections become bombs.
    final done = <List<(int, int)>>{};
    for (final entry in inRunH.entries) {
      final cell = entry.key;
      final vRun = inRunV[cell];
      if (vRun == null) continue;
      final hRun = entry.value;
      if (done.contains(hRun) && done.contains(vRun)) continue;
      final v = grid[cell.$1][cell.$2];
      if (v == -1) continue;
      created[cell] = kindOf(v) | specBomb;
      cleared.remove(cell);
      done.add(hRun);
      done.add(vRun);
    }
    for (final run in runs) {
      if (done.contains(run)) continue;
      if (run.length >= 5) {
        final cell = pick(run);
        created[cell] = 7 | specRainbow;
        cleared.remove(cell);
      } else if (run.length == 4) {
        final cell = pick(run);
        final horizontal = run[0].$1 == run[1].$1;
        created[cell] = kindOf(grid[cell.$1][cell.$2]) | (horizontal ? specLineH : specLineV);
        cleared.remove(cell);
      }
    }
    return created;
  }

  /// Try to swap two adjacent cells. Returns the cascade steps, or null when
  /// the swap is not allowed (not adjacent, nothing happens, or no moves
  /// left). A rejected swap costs no move.
  List<M3Step>? trySwap((int, int) a, (int, int) b) {
    if (over || !_adjacent(a, b)) return null;
    final va = grid[a.$1][a.$2], vb = grid[b.$1][b.$2];
    if (va == -1 || vb == -1) return null;
    shuffledLastMove = false;

    // Rainbow + anything: wipe the other tile's kind (whole board if both).
    if (specialOf(va) == specRainbow || specialOf(vb) == specRainbow) {
      moves--;
      final steps = <M3Step>[];
      final fired = <(int, int), int>{};
      final cleared = <(int, int)>{a, b};
      if (specialOf(va) == specRainbow && specialOf(vb) == specRainbow) {
        for (var r = 0; r < rows; r++) {
          for (var c = 0; c < cols; c++) {
            cleared.add((r, c));
          }
        }
      } else {
        final other = specialOf(va) == specRainbow ? vb : va;
        final targetKind = kindOf(other);
        if (targetKind < kinds) {
          for (var r = 0; r < rows; r++) {
            for (var c = 0; c < cols; c++) {
              if (grid[r][c] != -1 && kindOf(grid[r][c]) == targetKind) cleared.add((r, c));
            }
          }
        }
      }
      steps.add(_resolve(_expand(cleared, {}, fired), {}, fired, 0));
      _cascade(steps, a, b);
      return steps;
    }

    _swap(a, b);
    var runs = findRuns();
    if (runs.isEmpty) {
      // No match: a swapped line/bomb special fires anyway.
      final specCell = isSpecial(va) ? b : (isSpecial(vb) ? a : null);
      if (specCell == null) {
        _swap(a, b);
        return null;
      }
      moves--;
      final v = grid[specCell.$1][specCell.$2];
      final fired = <(int, int), int>{specCell: v};
      final cleared = _specialEffect(specCell.$1, specCell.$2, v)..add(specCell);
      final steps = <M3Step>[_resolve(_expand(cleared, {}, fired), {}, fired, 0)];
      _cascade(steps, a, b);
      return steps;
    }

    moves--;
    final steps = <M3Step>[];
    var step = 0;
    while (runs.isNotEmpty) {
      final cleared = <(int, int)>{for (final run in runs) ...run};
      final created = step == 0 ? _creations(runs, b, a, cleared) : _creations(runs, null, null, cleared);
      final fired = <(int, int), int>{};
      final expanded = _expand(cleared, created.keys.toSet(), fired);
      steps.add(_resolve(expanded, created, fired, step));
      step++;
      runs = findRuns();
    }
    _afterMove(steps);
    return steps;
  }

  void _cascade(List<M3Step> steps, (int, int) a, (int, int) b) {
    var step = steps.length;
    while (true) {
      final runs = findRuns();
      if (runs.isEmpty) break;
      final cleared = <(int, int)>{for (final run in runs) ...run};
      final created = _creations(runs, null, null, cleared);
      final fired = <(int, int), int>{};
      final expanded = _expand(cleared, created.keys.toSet(), fired);
      steps.add(_resolve(expanded, created, fired, step));
      step++;
    }
    _afterMove(steps);
  }

  void _afterMove(List<M3Step> steps) {
    if (!over && !hasMove()) {
      _shuffle();
      shuffledLastMove = true;
    }
  }

  /// Gravity + refill, recording every fall so the UI can animate it.
  List<M3Fall> _gravityAndRefill() {
    final falls = <M3Fall>[];
    for (var c = 0; c < cols; c++) {
      var w = rows - 1;
      for (var r = rows - 1; r >= 0; r--) {
        final v = grid[r][c];
        if (v != -1) {
          if (w != r) {
            grid[w][c] = v;
            grid[r][c] = -1;
            falls.add(M3Fall(col: c, from: r, to: w, value: v, fresh: false));
          }
          w--;
        }
      }
      var spawn = 0;
      for (var r = w; r >= 0; r--) {
        final v = _rnd.nextInt(kinds);
        grid[r][c] = v;
        spawn++;
        falls.add(M3Fall(col: c, from: r, to: r, value: v, fresh: true, spawnIndex: spawn));
      }
    }
    return falls;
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
    } while ((findRuns().isNotEmpty || !hasMove()) && guard < 50);
  }
}

/// One tile movement during gravity/refill. [from] is the row the tile starts
/// the animation in; fresh tiles start above the board (see [spawnIndex]).
class M3Fall {
  const M3Fall({required this.col, required this.from, required this.to, required this.value, required this.fresh, this.spawnIndex = 0});
  final int col, from, to, value;
  final bool fresh;

  /// 1 = first tile above the board, 2 = one row higher, and so on.
  final int spawnIndex;

  /// Row where the animation should start for this tile.
  double get startRow => fresh ? -(spawnIndex.toDouble()) : from.toDouble();
}

/// One cascade step: what cleared, what specials were created or fired, and
/// how tiles fell afterwards.
class M3Step {
  const M3Step({required this.cleared, required this.clearedValues, required this.created, required this.falls, required this.gained, required this.fired});
  final Set<(int, int)> cleared;

  /// Tile values at each cleared cell, captured before clearing (UI colours).
  final Map<(int, int), int> clearedValues;
  final Map<(int, int), int> created;
  final List<M3Fall> falls;
  final int gained;

  /// Special tiles that fired this step (swap-activated or chained), with
  /// the tile value each one had, so the UI can classify line/bomb/rainbow.
  final Map<(int, int), int> fired;
}
