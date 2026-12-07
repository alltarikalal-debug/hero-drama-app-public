import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/core/zt.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() => HeroConfig.apply(null));

  test('arena defaults hold when no dashboard config is present', () {
    expect(HeroConfig.arenaEnabled, true);
    expect(HeroConfig.arenaOpponents, 'seeded');
    expect(HeroConfig.arenaRoundsPerDay, 3);
    expect(HeroConfig.arenaRoundMinutes, 30);
    expect(HeroConfig.arenaPowerCeiling, 205);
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
    expect(HeroConfig.arenaEmotes, ['Go!', 'Great', 'Respect']);
    expect(HeroConfig.arenaFighterName('thunder'), 'Thunder');
    expect(HeroConfig.arenaFighterNames.length, 5);
  });

  test('dashboard values win', () {
    HeroConfig.apply({
      'arena': {
        'enabled': false,
        'roundsPerDay': 5,
        'powerCeiling': 300,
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
    expect(HeroConfig.arenaPowerCeiling, 300);
    expect(HeroConfig.arenaPeakHourStart, 20);
    expect(HeroConfig.arenaPeakHourEnd, 23);
    expect(HeroConfig.arenaGroupsEnabled, false);
    expect(HeroConfig.arenaChallengeEnabled, true);
    expect(HeroConfig.arenaSchoolStandings, 'lobby');
    expect(HeroConfig.arenaEmotes, ['冲', '厉害']);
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
        'powerCeiling': -4,
        'opponents': 'LIVE',
        'schoolStandings': 'somewhere',
        'emotes': [],
        'fighters': {'thunder': '   '},
        'seasonWeeks': 'x',
      },
    });
    expect(HeroConfig.arenaRoundsPerDay, 3, reason: 'out of range -> default');
    expect(HeroConfig.arenaPowerCeiling, 205);
    expect(HeroConfig.arenaOpponents, 'seeded');
    expect(HeroConfig.arenaSchoolStandings, 'ranks');
    expect(HeroConfig.arenaEmotes, ['Go!', 'Great', 'Respect']);
    expect(HeroConfig.arenaFighterName('thunder'), 'Thunder');
    expect(HeroConfig.arenaSeasonWeeks, 4);
  });

  test('arena pays through the shared games pot, never its own', () {
    HeroConfig.apply({'snake': {'pointsPerCoin': 20, 'dailyCapCoins': 80}});
    expect(HeroConfig.gamePointsPerCoin, 20);
    expect(HeroConfig.gameDailyCapCoins, 80);
    expect(HeroConfig.gameCoinsFor(100), 5);
  });
}
