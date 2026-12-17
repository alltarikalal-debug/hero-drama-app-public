import 'package:drama_now/core/hero_config.dart';
import 'package:flutter_test/flutter_test.dart';

/// The games economy is one server-controlled pot: 1 coin per 15 points, a
/// daily cap of 120 coins, shared by Snake, Match-3 and (when it awards) the
/// Arena. Both numbers come from the dashboard, and both have to survive a bad
/// or missing config.
void main() {
  setUp(() => HeroConfig.apply(null));

  test('defaults are 1 coin per 15 points and a 120 coin daily cap', () {
    expect(HeroConfig.gamePointsPerCoin, 15);
    expect(HeroConfig.gameDailyCapCoins, 120);
    expect(HeroConfig.gameResetHour, 0);
  });

  test('the shared names read the same dashboard values as the snake ones', () {
    expect(HeroConfig.gamePointsPerCoin, HeroConfig.snakePointsPerCoin);
    expect(HeroConfig.gameDailyCapCoins, HeroConfig.snakeDailyCapCoins);
    expect(HeroConfig.gameResetHour, HeroConfig.snakeResetHour);
  });

  test('a dashboard value changes the coin maths for every game', () {
    HeroConfig.apply({
      'snake': {'pointsPerCoin': 30, 'dailyCapCoins': 60, 'resetHour': 4},
    });
    expect(HeroConfig.gamePointsPerCoin, 30);
    expect(HeroConfig.gameDailyCapCoins, 60);
    expect(HeroConfig.gameResetHour, 4);
    // 150 points at 30 per coin = 5 coins; the old 15 would have given 10.
    expect(HeroConfig.gameCoinsFor(150), 5);
    expect(HeroConfig.snakeCoinsFor(150), 5);
  });

  test('junk config falls back to 15 and 120 instead of breaking the maths', () {
    HeroConfig.apply({
      'snake': {'pointsPerCoin': 'x', 'dailyCapCoins': -5, 'resetHour': 99},
    });
    expect(HeroConfig.gamePointsPerCoin, 15);
    expect(HeroConfig.gameDailyCapCoins, 120);
    expect(HeroConfig.gameResetHour, 0);
    expect(HeroConfig.gameCoinsFor(149), 9);
    expect(HeroConfig.gameCoinsFor(15), 1);
    expect(HeroConfig.gameCoinsFor(14), 0);
  });

  test('a zero points-per-coin never divides by zero', () {
    HeroConfig.apply({
      'snake': {'pointsPerCoin': 0},
    });
    expect(HeroConfig.gamePointsPerCoin, greaterThan(0));
  });
}
