import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/presentation/snake/snake_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() => HeroConfig.apply(null));

  // His ladder, in his numbers: after the free episodes 45/45/45 then
  // 60/60/60 then 45 for everything after. Positional among paid episodes, and
  // it slides with the free count.
  List<int> pricesOf(int total) => [
        for (var n = 1; n <= total; n++) HeroConfig.episodePrice(n, total),
      ];

  test('ten episodes, three free: 45/45/45/60/60/60/45', () {
    expect(pricesOf(10), [0, 0, 0, 45, 45, 45, 60, 60, 60, 45]);
  });

  test('twenty episodes: the tail stays 45 instead of repeating the peak', () {
    final p = pricesOf(20);
    expect(p.sublist(0, 3), [0, 0, 0]);
    expect(p.sublist(3, 6), [45, 45, 45]);
    expect(p.sublist(6, 9), [60, 60, 60]);
    expect(p.sublist(9), everyElement(45));
  });

  test('five episodes: only the first two paid prices are used', () {
    expect(pricesOf(5), [0, 0, 0, 45, 45]);
  });

  test('the ladder slides with the free count, it is not pinned to numbers', () {
    HeroConfig.apply({
      'unlock': {'freeEpisodes': 1},
    });
    expect(pricesOf(6), [0, 45, 45, 45, 60, 60]);
    HeroConfig.apply(null);
  });

  test('server settings override the defaults, bad values fall back', () {
    HeroConfig.apply({
      'unlock': {'freeEpisodes': 5, 'ladder': [10, 20]},
      'snake': {'pointsPerCoin': 'x', 'dailyCapCoins': 50},
    });
    expect(HeroConfig.episodePrice(6, 20), 10);
    expect(HeroConfig.episodePrice(7, 20), 20);
    expect(HeroConfig.episodePrice(8, 20), 20, reason: 'the last price repeats');
    expect(HeroConfig.episodePrice(5, 20), 0);
    expect(HeroConfig.snakePointsPerCoin, 15);
    expect(HeroConfig.snakeDailyCapCoins, 50);
  });

  test('search: sorts, suggestions and Chinese defaults', () {
    expect(HeroConfig.searchSorts, ['relevance', 'newest', 'rating', 'views']);
    expect(HeroConfig.searchDefaultSort, 'relevance');
    expect(HeroConfig.searchSuggestionsEnabled, isTrue);
    expect(HeroConfig.searchMaxSuggestions, 6);

    HeroConfig.apply({
      'search': {
        'defaultSort': 'rating',
        'enabledSorts': 'relevance, rating',
        'suggestionsEnabled': false,
        'maxSuggestions': 3,
      },
    });
    expect(HeroConfig.searchSorts, ['relevance', 'rating']);
    expect(HeroConfig.searchDefaultSort, 'rating');
    expect(HeroConfig.searchSuggestionsEnabled, isFalse);
    expect(HeroConfig.searchMaxSuggestions, 3);

    HeroConfig.apply({
      'search': {'defaultSort': 'views', 'enabledSorts': ['relevance']}
    });
    expect(HeroConfig.searchDefaultSort, 'relevance');
  });

  test('paywall: no invented urgency or stats by default', () {
    expect(HeroConfig.paywallOfferEndsAt, isNull);
    expect(HeroConfig.paywallOfferRemaining, isNull);
    expect(HeroConfig.paywallSocialProof, isEmpty);
  });

  test('paywall: countdown only while a real deadline is in the future', () {
    final soon = DateTime.now().toUtc().add(const Duration(hours: 2));
    HeroConfig.apply({
      'paywall': {'offerEndsAt': soon.toIso8601String(), 'socialProof': 'Join 1,200 readers'},
    });
    final left = HeroConfig.paywallOfferRemaining;
    expect(left, isNotNull);
    expect(left!.inMinutes, closeTo(120, 2));
    expect(HeroConfig.paywallSocialProof, 'Join 1,200 readers');

    final past = DateTime.now().toUtc().subtract(const Duration(minutes: 1));
    HeroConfig.apply({'paywall': {'offerEndsAt': past.toIso8601String()}});
    expect(HeroConfig.paywallOfferEndsAt, isNotNull);
    expect(HeroConfig.paywallOfferRemaining, isNull);

    HeroConfig.apply({'paywall': {'offerEndsAt': 'not a date'}});
    expect(HeroConfig.paywallOfferRemaining, isNull);
  });

  test('economy target: an hour of snake unlocks at most 3 episodes', () {
    // 40 rounds of 90 s, ~40 points each: 2 coins per round, capped at 120/day.
    final coins = (40 * HeroConfig.snakeCoinsFor(40)).clamp(0, HeroConfig.snakeDailyCapCoins);
    expect(coins ~/ 30, lessThanOrEqualTo(3));
  });

  test('snake engine: walls kill, lantern grows and scores 5', () {
    final e = SnakeEngine(cols: 9, rows: 9, seed: 1);
    final len = e.body.length;
    e.food = SnakeCell(e.body.first.x + 1, e.body.first.y);
    expect(e.step(), true);
    expect(e.score, SnakeEngine.kFoodPoints);
    expect(e.body.length, len + 1);
    var guard = 0;
    while (e.step() && guard++ < 50) {}
    expect(e.alive, false);
  });

  test('snake engine: cannot reverse into itself', () {
    final e = SnakeEngine(cols: 9, rows: 9, seed: 2);
    e.turn(SnakeDir.left);
    expect(e.step(), true);
    expect(e.dir, SnakeDir.right);
  });
}
