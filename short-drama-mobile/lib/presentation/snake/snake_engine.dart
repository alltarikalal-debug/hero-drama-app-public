import 'dart:math' as math;

enum SnakeDir { up, down, left, right }

/// Reward lanterns that show up now and then.
/// power: big snake, x2 points, smashes pillars (10 s).
/// slow:  slows the snake down (6 s), a helper.
/// trap:  faster snake AND reversed controls (8 s), a risk.
enum SnakeBonusKind { power, slow, trap }

enum SnakeEventKind { eat, bonusSpawn, bonusEat, bonusExpire, effectEnd, levelUp, crush, die }

class SnakeCell {
  const SnakeCell(this.x, this.y);
  final int x;
  final int y;
  @override
  bool operator ==(Object other) => other is SnakeCell && other.x == x && other.y == y;
  @override
  int get hashCode => x * 1000 + y;
}

class SnakeEvent {
  const SnakeEvent(this.kind, {this.cell, this.points = 0, this.bonus, this.level = 0});
  final SnakeEventKind kind;
  final SnakeCell? cell;
  final int points;
  final SnakeBonusKind? bonus;
  final int level;
}

class SnakeBonus {
  SnakeBonus(this.kind, this.cell, this.ttlMs) : maxMs = ttlMs;
  final SnakeBonusKind kind;
  final SnakeCell cell;
  double ttlMs;
  final double maxMs;
}

/// Pure game rules (no Flutter), unit-tested. A lantern is worth [kFoodPoints].
class SnakeEngine {
  SnakeEngine({this.cols = 17, this.rows = 23, int? seed}) : _rnd = math.Random(seed) {
    reset();
  }

  /// Points per lantern. About 8 lanterns in a 90 s round = 40 points.
  static const int kFoodPoints = 5;
  static const int kLanternsPerLevel = 6;
  static const int kMaxLevel = 8;
  static const int kBonusEvery = 4; // a reward lantern after every 4th lantern
  static const Map<SnakeBonusKind, int> kEffectMs = {
    SnakeBonusKind.power: 10000,
    SnakeBonusKind.slow: 6000,
    SnakeBonusKind.trap: 8000,
  };
  static const Map<SnakeBonusKind, int> kBonusPoints = {
    SnakeBonusKind.power: 15,
    SnakeBonusKind.slow: 5,
    SnakeBonusKind.trap: 10,
  };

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

  int level = 1;
  int eaten = 0;
  int _bonusesSpawned = 0;
  int _pendingGrow = 0;
  List<SnakeCell> obstacles = [];
  SnakeBonus? bonus;
  SnakeBonusKind? effect;
  double effectMs = 0;
  final List<SnakeEvent> _events = [];

  void reset() {
    final cx = cols ~/ 2, cy = rows ~/ 2;
    body = [SnakeCell(cx, cy), SnakeCell(cx - 1, cy), SnakeCell(cx - 2, cy), SnakeCell(cx - 3, cy)];
    dir = SnakeDir.right;
    score = 0;
    alive = true;
    level = 1;
    eaten = 0;
    _bonusesSpawned = 0;
    _pendingGrow = 0;
    obstacles = [];
    bonus = null;
    effect = null;
    effectMs = 0;
    _events.clear();
    _queue.clear();
    prevTail = body.last;
    ateLast = false;
    food = _placeFood();
  }

  /// Events since the last call (eat, level up, crush, ...). The screen turns
  /// them into sounds, particles and floating score text.
  List<SnakeEvent> drainEvents() {
    final out = List<SnakeEvent>.of(_events);
    _events.clear();
    return out;
  }

  bool _occupied(SnakeCell c) =>
      body.contains(c) || obstacles.contains(c) || (bonus?.cell == c);

  SnakeCell _placeFood() {
    final free = <SnakeCell>[];
    for (var x = 0; x < cols; x++) {
      for (var y = 0; y < rows; y++) {
        final c = SnakeCell(x, y);
        if (!_occupied(c)) free.add(c);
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

  static SnakeDir _flip(SnakeDir d) => switch (d) {
        SnakeDir.up => SnakeDir.down,
        SnakeDir.down => SnakeDir.up,
        SnakeDir.left => SnakeDir.right,
        SnakeDir.right => SnakeDir.left,
      };

  bool get reversed => effect == SnakeBonusKind.trap;
  bool get isBig => effect == SnakeBonusKind.power;

  /// Queue a turn. Reversals and repeats are ignored; at most 2 queued.
  /// Under the trap lantern the controls are mirrored.
  void turn(SnakeDir input) {
    final d = reversed ? _flip(input) : input;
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
    final growing = eating || _pendingGrow > 0;
    final tail = body.last;
    // The tail cell is free to enter unless we are growing this step.
    final hitsBody = body.sublist(0, growing ? body.length : body.length - 1).contains(n);
    final outside = n.x < 0 || n.y < 0 || n.x >= cols || n.y >= rows;
    var hitsPillar = obstacles.contains(n);
    if (hitsPillar && isBig) {
      obstacles.remove(n);
      hitsPillar = false;
      final p = 3;
      score += p;
      _events.add(SnakeEvent(SnakeEventKind.crush, cell: n, points: p));
    }
    if (outside || hitsBody || hitsPillar) {
      alive = false;
      _events.add(SnakeEvent(SnakeEventKind.die, cell: h));
      return false;
    }
    body.insert(0, n);
    prevTail = tail;
    ateLast = growing;
    if (_pendingGrow > 0 && !eating) _pendingGrow--;
    if (growing) {
      // keep tail (no removeLast)
    } else {
      body.removeLast();
    }

    if (eating) {
      final p = kFoodPoints * (isBig ? 2 : 1);
      score += p;
      eaten++;
      _events.add(SnakeEvent(SnakeEventKind.eat, cell: n, points: p));
      final lv = math.min(kMaxLevel, 1 + eaten ~/ kLanternsPerLevel);
      if (lv > level) {
        level = lv;
        _buildObstacles();
        _events.add(SnakeEvent(SnakeEventKind.levelUp, level: level));
      }
      food = _placeFood();
      if (bonus == null && eaten % kBonusEvery == 0) _spawnBonus();
    }

    final b = bonus;
    if (b != null && b.cell == n) {
      final p = kBonusPoints[b.kind]!;
      score += p;
      effect = b.kind;
      effectMs = kEffectMs[b.kind]!.toDouble();
      if (b.kind == SnakeBonusKind.power) _pendingGrow += 2;
      bonus = null;
      _events.add(SnakeEvent(SnakeEventKind.bonusEat, cell: n, points: p, bonus: b.kind));
    }
    return true;
  }

  void _spawnBonus() {
    final free = <SnakeCell>[];
    for (var x = 1; x < cols - 1; x++) {
      for (var y = 1; y < rows - 1; y++) {
        final c = SnakeCell(x, y);
        if (!_occupied(c) && c != food) free.add(c);
      }
    }
    if (free.isEmpty) return;
    // Rotate so the player meets all three in turn, with a little luck on top.
    final order = [SnakeBonusKind.power, SnakeBonusKind.slow, SnakeBonusKind.trap];
    var kind = order[_bonusesSpawned % 3];
    if (_rnd.nextInt(4) == 0) kind = order[_rnd.nextInt(3)];
    _bonusesSpawned++;
    final cell = free[_rnd.nextInt(free.length)];
    bonus = SnakeBonus(kind, cell, 9000);
    _events.add(SnakeEvent(SnakeEventKind.bonusSpawn, cell: cell, bonus: kind));
  }

  /// Level 3 and up: scattered stone pillars (more each level, max 10).
  void _buildObstacles() {
    obstacles = [];
    final count = level < 3 ? 0 : math.min(10, (level - 2) * 2);
    var tries = 0;
    while (obstacles.length < count && tries < 400) {
      tries++;
      final c = SnakeCell(1 + _rnd.nextInt(cols - 2), 1 + _rnd.nextInt(rows - 2));
      if (body.contains(c) || c == food || bonus?.cell == c) continue;
      final h = body.first;
      if ((c.x - h.x).abs() + (c.y - h.y).abs() < 6) continue;
      // no pillar touching another pillar: never builds a pocket
      if (obstacles.any((o) => (o.x - c.x).abs() <= 1 && (o.y - c.y).abs() <= 1)) continue;
      obstacles.add(c);
    }
    if (obstacles.contains(food)) food = _placeFood();
  }

  /// Advance timers by [ms] of play time (not called while paused).
  void tick(double ms) {
    if (!alive) return;
    if (effect != null) {
      effectMs -= ms;
      if (effectMs <= 0) {
        final e = effect;
        effect = null;
        effectMs = 0;
        _events.add(SnakeEvent(SnakeEventKind.effectEnd, bonus: e));
      }
    }
    final b = bonus;
    if (b != null) {
      b.ttlMs -= ms;
      if (b.ttlMs <= 0) {
        bonus = null;
        _events.add(SnakeEvent(SnakeEventKind.bonusExpire, cell: b.cell, bonus: b.kind));
      }
    }
  }

  /// Fraction of the current effect left, 0..1 (for the HUD bar).
  double get effectLeft {
    final e = effect;
    if (e == null) return 0;
    return (effectMs / kEffectMs[e]!).clamp(0.0, 1.0);
  }

  /// Step interval before effects, same curve as before.
  int get baseStepMs => math.max(85, 150 - (score ~/ 25) * 6);

  /// Step interval in ms. Slow lantern x1.6, trap lantern x0.65 (never below 55).
  int get stepMs {
    final b = baseStepMs;
    return switch (effect) {
      SnakeBonusKind.slow => (b * 1.6).round(),
      SnakeBonusKind.trap => math.max(55, (b * 0.65).round()),
      _ => b,
    };
  }
}