import 'watch_snapshot.dart';

/// What a mission counts. Every metric is read off [WatchSnapshot], which only
/// ever holds verified playback.
enum MissionMetric {
  /// Episodes finished in the period.
  episodes,

  /// Accumulated playing minutes in the period.
  minutes,

  /// Different series finished at least one episode in the period.
  distinctSeries,

  /// Different worlds (companions, or Classic) watched in the period.
  distinctWorlds,

  /// Episodes finished between 20:00 and 22:59 local.
  peakEpisodes,

  /// Days in the period with at least one finished episode.
  activeDays,

  /// Series watched through to their last episode.
  seriesFinished,
}

/// How long a mission runs. A daily mission's progress starts again at local
/// midnight; a weekly one's on Monday at 00:00. A lifetime mission never
/// resets and pays once.
enum MissionScope { daily, weekly, lifetime }

/// One mission. The catalogue below is the whole feature: no config key, no
/// dashboard field, no server. That keeps the wiring matrix untouched and the
/// set identical in every world and in Classic.
class MissionDef {
  const MissionDef({
    required this.id,
    required this.scope,
    required this.metric,
    required this.target,
    required this.coins,
    required this.title,
    required this.description,
  });

  /// Stable id. It is half of the claim key, so it must never be renamed once
  /// a build is out: a rename would let a claimed mission pay again.
  final String id;
  final MissionScope scope;
  final MissionMetric metric;

  /// Amount of [metric] needed. For [MissionMetric.minutes] this is minutes.
  final int target;
  final int coins;
  final String title;

  /// One line, English, no jargon.
  final String description;
}

/// The twelve missions: five daily, four weekly, three that never close.
///
/// Order is the progression the player feels inside each scope: the cheapest
/// ask first, the one that needs a habit last.
const List<MissionDef> kMissions = <MissionDef>[
  // --- Today: 60 coins if you clear all five -------------------------------
  MissionDef(
    id: 'd_peak',
    scope: MissionScope.daily,
    metric: MissionMetric.peakEpisodes,
    target: 1,
    coins: 8,
    title: 'Peak hour',
    description: 'Finish an episode between 20:00 and 23:00.',
  ),
  MissionDef(
    id: 'd_min20',
    scope: MissionScope.daily,
    metric: MissionMetric.minutes,
    target: 20,
    coins: 12,
    title: 'Twenty minutes in',
    description: 'Watch 20 minutes today.',
  ),
  MissionDef(
    id: 'd_series3',
    scope: MissionScope.daily,
    metric: MissionMetric.distinctSeries,
    target: 3,
    coins: 12,
    title: 'Sampler',
    description: 'Finish an episode in 3 different series today.',
  ),
  MissionDef(
    id: 'd_worlds2',
    scope: MissionScope.daily,
    metric: MissionMetric.distinctWorlds,
    target: 2,
    coins: 13,
    title: 'Two worlds',
    description: 'Finish an episode in 2 different worlds today.',
  ),
  MissionDef(
    id: 'd_ep3',
    scope: MissionScope.daily,
    metric: MissionMetric.episodes,
    target: 3,
    coins: 15,
    title: 'Three tonight',
    description: 'Finish 3 episodes today.',
  ),

  // --- This week: 180 coins across the week --------------------------------
  MissionDef(
    id: 'w_min180',
    scope: MissionScope.weekly,
    metric: MissionMetric.minutes,
    target: 180,
    coins: 40,
    title: 'Three hours',
    description: 'Watch 3 hours this week.',
  ),
  MissionDef(
    id: 'w_ep15',
    scope: MissionScope.weekly,
    metric: MissionMetric.episodes,
    target: 15,
    coins: 45,
    title: 'Fifteen this week',
    description: 'Finish 15 episodes this week.',
  ),
  MissionDef(
    id: 'w_days5',
    scope: MissionScope.weekly,
    metric: MissionMetric.activeDays,
    target: 5,
    coins: 45,
    title: 'Five days running',
    description: 'Finish an episode on 5 different days this week.',
  ),
  MissionDef(
    id: 'w_series2',
    scope: MissionScope.weekly,
    metric: MissionMetric.seriesFinished,
    target: 2,
    coins: 50,
    title: 'Two whole series',
    description: 'Watch 2 series through to their last episode this week.',
  ),

  // --- Long game: 160 coins, once each -------------------------------------
  MissionDef(
    id: 'l_min600',
    scope: MissionScope.lifetime,
    metric: MissionMetric.minutes,
    target: 600,
    coins: 50,
    title: 'Ten-hour marathon',
    description: 'Watch 10 hours in total.',
  ),
  MissionDef(
    id: 'l_ep100',
    scope: MissionScope.lifetime,
    metric: MissionMetric.episodes,
    target: 100,
    coins: 55,
    title: 'Hundred-episode club',
    description: 'Finish 100 episodes in total.',
  ),
  MissionDef(
    id: 'l_series10',
    scope: MissionScope.lifetime,
    metric: MissionMetric.seriesFinished,
    target: 10,
    coins: 55,
    title: 'Ten series done',
    description: 'Watch 10 series through to their last episode.',
  ),
];

/// Coins from the five daily missions: 8+12+12+13+15.
const int kDailyMissionCoins = 60;

/// Coins from the four weekly missions: 40+45+45+50.
const int kWeeklyMissionCoins = 180;

/// Coins from the three lifetime missions, paid once each: 50+55+55.
const int kLifetimeMissionCoins = 160;

/// The most a player can take from missions on a single day: every daily
/// mission (60) plus the largest one-off claim available (50). 110 stays under
/// the games' 120-coin daily cap, so missions never dwarf the games.
const int kMissionDayCeiling = kDailyMissionCoins + 50;

/// Progress of [metric] in [snapshot]. Raw: the board clamps for display.
int progressFor(MissionMetric metric, WatchSnapshot snapshot) {
  switch (metric) {
    case MissionMetric.episodes:
      return snapshot.episodesFinished;
    case MissionMetric.minutes:
      return snapshot.minutes;
    case MissionMetric.distinctSeries:
      return snapshot.distinctSeries;
    case MissionMetric.distinctWorlds:
      return snapshot.distinctWorlds;
    case MissionMetric.peakEpisodes:
      return snapshot.peakEpisodes;
    case MissionMetric.activeDays:
      return snapshot.activeDays;
    case MissionMetric.seriesFinished:
      return snapshot.seriesFinished;
  }
}
