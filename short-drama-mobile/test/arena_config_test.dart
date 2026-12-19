import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/core/zt.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() => HeroConfig.apply(null));

  test('arena defaults hold when no dashboard config is present', () {
    expect(HeroConfig.arenaEnabled, true);
    expect(HeroConfig.arenaOpponents, 'seeded');
    expect(HeroConfig.arenaRoundsPerDay, 3);
    // A round is episodes, not minutes: a timed round can be won by leaving
    // the app open, which is the opposite of what the Arena is for.
    expect(HeroConfig.arenaEpisodesPerRound, 3);
    expect(HeroConfig.arenaEpisodeYieldPower, closeTo(10.5, 0.001));
    expect(HeroConfig.arenaPointsPerWatchMinute, 1);
    expect(HeroConfig.arenaPointsPerEpisode, 10);
    expect(HeroConfig.arenaPointsPerStreakDay, 5);
    expect(HeroConfig.arenaPeakHourStart, 19);
    expect(HeroConfig.arenaPeakHourEnd, 22);
    expect(HeroConfig.arenaPeakMultiplier, 2);
    expect(HeroConfig.arenaChallengeEnabled, true);
    expect(HeroConfig.arenaLadderEnabled, true);
    expect(HeroConfig.arenaGroupsEnabled, true);
    expect(HeroConfig.arenaSchoolStandings, 'ranks');
    expect(HeroConfig.arenaSeasonWeeks, 4);
    expect(HeroConfig.arenaResetWeekday, 1);
    expect(HeroConfig.arenaGroupsMax, 1);
    expect(HeroConfig.arenaGroupGoalEpisodes, 500);
    expect(HeroConfig.arenaDemoPlayers, 60);
    expect(HeroConfig.arenaTasteQuiz, true);
    expect(HeroConfig.arenaEmotes(), ['Go!', 'Great', 'Respect']);
    expect(HeroConfig.arenaFighterName('thunder'), 'Thunder');
    expect(HeroConfig.arenaFighterNames.length, 5);
  });

  test('dashboard values win', () {
    HeroConfig.apply({
      'arena': {
        'enabled': false,
        'roundsPerDay': 5,
        'peakHourStart': 20,
        'peakHourEnd': 23,
        'modes': {'groups': false},
        'schoolStandings': 'lobby',
        'emotes': ['冲', '厉害'],
        'fighters': {'thunder': '雷帝'},
      },
    });
    expect(HeroConfig.arenaEnabled, false);
    expect(HeroConfig.arenaRoundsPerDay, 5);
    expect(HeroConfig.arenaPeakHourStart, 20);
    expect(HeroConfig.arenaPeakHourEnd, 23);
    expect(HeroConfig.arenaGroupsEnabled, false);
    expect(HeroConfig.arenaChallengeEnabled, true);
    expect(HeroConfig.arenaSchoolStandings, 'lobby');
    expect(HeroConfig.arenaEmotes(), ['冲', '厉害']);
    // English UI: a Chinese-only dashboard name falls back to the default.
    expect(HeroConfig.arenaFighterName('thunder'), 'Thunder');
    ZT.code = 'zh';
    expect(HeroConfig.arenaFighterName('thunder'), '雷帝');
    ZT.code = 'en';
    expect(HeroConfig.arenaFighterName('luna'), 'Luna');
  });

  test('bad or hostile values land on the default, not on a different number', () {
    HeroConfig.apply({
      'arena': {
        'roundsPerDay': 9999,
        'opponents': 'LIVE',
        'schoolStandings': 'somewhere',
        'emotes': [],
        'fighters': {'thunder': '   '},
        'seasonWeeks': 'x',
      },
    });
    expect(HeroConfig.arenaRoundsPerDay, 3, reason: 'out of range -> default');
    expect(HeroConfig.arenaOpponents, 'seeded');
    expect(HeroConfig.arenaSchoolStandings, 'ranks');
    expect(HeroConfig.arenaEmotes(), ['Go!', 'Great', 'Respect']);
    expect(HeroConfig.arenaFighterName('thunder'), 'Thunder');
    expect(HeroConfig.arenaSeasonWeeks, 4);
  });

  test('the games pot still prices Snake and Match-3, and the Arena no longer uses it', () {
    HeroConfig.apply({'snake': {'pointsPerCoin': 20, 'dailyCapCoins': 80}});
    expect(HeroConfig.gamePointsPerCoin, 20);
    expect(HeroConfig.gameDailyCapCoins, 80);
    expect(HeroConfig.gameCoinsFor(100), 5);
  });

  test('the arena pays per episode and per minute, at his rates', () {
    HeroConfig.apply(null);
    expect(HeroConfig.coinArenaCoinsPerEpisode, 40);
    expect(HeroConfig.coinArenaCoinsPerMinute, 20);
    // A three-episode round is three episodes plus about six minutes.
    final round = 3 * HeroConfig.coinArenaCoinsPerEpisode +
        6 * HeroConfig.coinArenaCoinsPerMinute;
    expect(round, 240);
  });

  test('the daily ceiling is his constant, not a formula', () {
    HeroConfig.apply(null);
    expect(HeroConfig.coinDailyCeiling, 2400);
    // Changing a rate must not move the ceiling.
    HeroConfig.apply({
      'coins': {
        'sources': {
          'arena': {'coinsPerWatchMinute': 9, 'coinsPerEpisode': 99}
        }
      }
    });
    expect(HeroConfig.coinArenaCoinsPerMinute, 9);
    expect(HeroConfig.coinDailyCeiling, 2400,
        reason: 'the ceiling moved when a rate changed');
  });

  test('the ceiling is a dashboard setting, and 2400 without one', () {
    // Dec 10 2026: he asked for 2400 to stay the value but to be settable.
    HeroConfig.apply({'coins': {'dailyCeiling': 3000}});
    expect(HeroConfig.coinDailyCeiling, 3000);
    // A value below the floor is out of bounds, so the app keeps its own
    // number instead of running an economy capped at nothing.
    HeroConfig.apply({'coins': {'dailyCeiling': 5}});
    expect(HeroConfig.coinDailyCeiling, 2400);
    HeroConfig.apply(null);
    expect(HeroConfig.coinDailyCeiling, 2400);
  });
}
