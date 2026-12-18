import 'package:drama_now/presentation/snake/snake_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  SnakeEngine eng() => SnakeEngine(seed: 1);

  test('stepMs keeps the old curve with no effect', () {
    final e = eng();
    expect(e.stepMs, 150);
    e.score = 50;
    expect(e.stepMs, 138);
  });

  test('eating a lantern scores and emits an eat event', () {
    final e = eng();
    final h = e.body.first;
    e.food = SnakeCell(h.x + 1, h.y);
    expect(e.step(), isTrue);
    expect(e.score, SnakeEngine.kFoodPoints);
    expect(e.drainEvents().any((x) => x.kind == SnakeEventKind.eat), isTrue);
  });

  test('trap mirrors controls and speeds up; slow slows down', () {
    final e = eng();
    e.effect = SnakeBonusKind.trap;
    e.effectMs = 8000;
    e.turn(SnakeDir.up);
    e.step();
    expect(e.dir, SnakeDir.down);
    expect(e.stepMs, lessThan(e.baseStepMs));
    e.effect = SnakeBonusKind.slow;
    expect(e.stepMs, greaterThan(e.baseStepMs));
  });

  test('effects expire with tick', () {
    final e = eng();
    e.effect = SnakeBonusKind.power;
    e.effectMs = 100;
    e.tick(150);
    expect(e.effect, isNull);
    expect(e.drainEvents().any((x) => x.kind == SnakeEventKind.effectEnd), isTrue);
  });

  test('power smashes a pillar, normal snake dies on it', () {
    final e = eng();
    final h = e.body.first;
    e.obstacles = [SnakeCell(h.x + 1, h.y)];
    e.effect = SnakeBonusKind.power;
    e.effectMs = 5000;
    expect(e.step(), isTrue);
    expect(e.obstacles, isEmpty);
    final f = eng();
    final g = f.body.first;
    f.obstacles = [SnakeCell(g.x + 1, g.y)];
    expect(f.step(), isFalse);
  });

  test('12th lantern spawns a reward lantern and level 3 builds pillars', () {
    final e = eng();
    e.eaten = 11;
    final h = e.body.first;
    e.food = SnakeCell(h.x + 1, h.y);
    expect(e.step(), isTrue);
    expect(e.level, 3);
    expect(e.obstacles, isNotEmpty);
    expect(e.bonus, isNotNull);
  });
}
