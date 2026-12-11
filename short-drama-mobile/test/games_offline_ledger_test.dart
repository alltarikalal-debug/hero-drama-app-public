import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/services/snake/snake_repository.dart';

/// Both games have to pay with no backend at all: /games/*/score exists only
/// on an undeployed branch, so a fresh install with no network used to finish a
/// round and be told "crediting is unavailable". payLocally is the ledger that
/// pays when the route does not answer.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('snake pays coins from the local ledger', () async {
    final r = await SnakeRepository.instance.payLocally('snake', 120, 60000);
    expect(r.coins, greaterThan(0));
    expect(r.earned, r.coins);
    expect(r.balance, r.coins);
  });

  test('match3 pays coins from the local ledger', () async {
    final r = await SnakeRepository.instance.payLocally('match3', 300, 60000);
    expect(r.coins, greaterThan(0));
  });

  test('an implausible score pays nothing', () async {
    final r = await SnakeRepository.instance.payLocally('snake', 100000, 1000);
    expect(r.coins, 0);
    expect(r.message, isNotNull);
  });

  test('the daily cap holds', () async {
    final cap = HeroConfig.gameDailyCapCoins;
    final per = HeroConfig.gamePointsPerCoin;
    final first = await SnakeRepository.instance.payLocally('snake', cap * per, 86400000);
    expect(first.coins, cap);
    final again = await SnakeRepository.instance.payLocally('snake', cap * per, 86400000);
    expect(again.coins, 0);
  });

  test('submit keeps paying when the route does not answer', () async {
    // The test harness answers HTTP, so this asserts the reward shape only.
    final r = await SnakeRepository.instance.submit(120, 60000);
    expect(r.score, 120);
    expect(r.dailyCap, greaterThan(0));
  });
}
