// 154: match-3 wiped the score at every level advance, so level 2 opened with
// 0 points against a goal of -128/100, and level 1's coins were never paid.
// 155: the goal row printed "128/60" while the level-complete banner was up.
import 'package:drama_now/presentation/match3/match3_engine.dart';
import 'package:drama_now/presentation/match3/match3_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a new level keeps the score and restores the moves (154)', () {
    final e = Match3Engine(cols: 8, rows: 8, kinds: 5, startMoves: 20);
    e.score = 128;
    e.moves = 3;
    e.resetBoard();
    expect(e.score, 128,
        reason: 'resetBoard() zeroed the score, which is what made the goal '
            'row negative on the next level');
    expect(e.moves, 20, reason: 'the move budget was not restored');
    expect(e.findRuns(), isEmpty, reason: 'the new grid has runs on it');
  });

  test('a full reset still starts from zero', () {
    final e = Match3Engine(cols: 8, rows: 8, kinds: 5, startMoves: 20);
    e.score = 128;
    e.reset();
    expect(e.score, 0);
  });

  test('the goal row never shows a numerator above its denominator (155)', () {
    expect(match3GoalLabel(128, 60), '60/60');
    expect(match3GoalLabel(0, 100), '0/100');
    expect(match3GoalLabel(-128, 100), '0/100',
        reason: 'a negative progress figure is the defect, not a state');
    expect(match3GoalLabel(37, 100), '37/100');
  });
}
