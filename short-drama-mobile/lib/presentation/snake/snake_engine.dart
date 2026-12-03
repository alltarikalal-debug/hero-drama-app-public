import 'dart:math' as math;

enum SnakeDir { up, down, left, right }

class SnakeCell {
  const SnakeCell(this.x, this.y);
  final int x;
  final int y;
  @override
  bool operator ==(Object o) => o is SnakeCell && o.x == x && o.y == y;
  @override
  int get hashCode => x * 1000 + y;
}

/// Pure game rules (no Flutter), unit-tested. A lantern is worth [kFoodPoints].
class SnakeEngine {
  SnakeEngine({this.cols = 17, this.rows = 23, int? seed}) : _rnd = math.Random(seed) {
    reset();
  }

  /// Points per lantern. About 8 lanterns in a 90 s round = 40 points.
  static const int kFoodPoints = 5;

  final int cols;
  final int rows;
  final math.Random _rnd;

  late List<SnakeCell> body; // head first
  late SnakeDir dir;
  late SnakeCell food;
  int score = 0;
  bool alive = true;
  final List<SnakeDir> _queue = [];
  SnakeCell? prevTail; // where the tail was before the last step (for smooth drawing)
  bool ateLast = false;

  void reset() {
    final cx = cols ~/ 2, cy = rows ~/ 2;
    body = [SnakeCell(cx, cy), SnakeCell(cx - 1, cy), SnakeCell(cx - 2, cy), SnakeCell(cx - 3, cy)];
    dir = SnakeDir.right;
    score = 0;
    alive = true;
    _queue.clear();
    prevTail = body.last;
    ateLast = false;
    food = _placeFood();
  }

  SnakeCell _placeFood() {
    final free = <SnakeCell>[];
    for (var x = 0; x < cols; x++) {
      for (var y = 0; y < rows; y++) {
        final c = SnakeCell(x, y);
        if (!body.contains(c)) free.add(c);
      }
    }
    if (free.isEmpty) return body.first;
    return free[_rnd.nextInt(free.length)];
  }

  static bool _opposite(SnakeDir a, SnakeDir b) =>
      (a == SnakeDir.up && b == SnakeDir.down) ||
      (a == SnakeDir.down && b == SnakeDir.up) ||
      (a == SnakeDir.left && b == SnakeDir.right) ||
      (a == SnakeDir.right && b == SnakeDir.left);

  /// Queue a turn. Reversals and repeats are ignored; at most 2 queued.
  void turn(SnakeDir d) {
    final last = _queue.isNotEmpty ? _queue.last : dir;
    if (d == last || _opposite(d, last)) return;
    if (_queue.length < 2) _queue.add(d);
  }

  /// Advance one cell. Returns false when the snake died on this step.
  bool step() {
    if (!alive) return false;
    if (_queue.isNotEmpty) dir = _queue.removeAt(0);
    final h = body.first;
    final n = switch (dir) {
      SnakeDir.up => SnakeCell(h.x, h.y - 1),
      SnakeDir.down => SnakeCell(h.x, h.y + 1),
      SnakeDir.left => SnakeCell(h.x - 1, h.y),
      SnakeDir.right => SnakeCell(h.x + 1, h.y),
    };
    final eating = n == food;
    final tail = body.last;
    // The tail cell is free to enter unless we are growing this step.
    final hitsBody = body.sublist(0, eating ? body.length : body.length - 1).contains(n);
    if (n.x < 0 || n.y < 0 || n.x >= cols || n.y >= rows || hitsBody) {
      alive = false;
      return false;
    }
    body.insert(0, n);
    prevTail = tail;
    ateLast = eating;
    if (eating) {
      score += kFoodPoints;
      food = _placeFood();
    } else {
      body.removeLast();
    }
    return true;
  }

  /// Step interval in ms; speeds up slowly, never below 85 ms.
  int get stepMs => math.max(85, 150 - (score ~/ 25) * 6);
}
