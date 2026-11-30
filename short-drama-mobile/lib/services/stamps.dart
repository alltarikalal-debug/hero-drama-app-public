import 'level_service.dart';

/// A stamp is earned from real counters only. Stars = stamps earned.
class Stamp {
  const Stamp(this.id, this.title, this.how, this.earned);
  final String id, title, how;
  final bool earned;
}

class StampInput {
  const StampInput({
    required this.episodes,
    required this.streak,
    required this.level,
    required this.visits,
    required this.accessoryXp,
    required this.seriesFinished,
  });
  final int episodes, streak, level, visits, accessoryXp, seriesFinished;
}

List<Stamp> computeStamps(StampInput i) => [
      Stamp('first', 'First episode', 'Finish 1 episode', i.episodes >= 1),
      Stamp('ten', 'Ten episodes', 'Finish 10 episodes', i.episodes >= 10),
      Stamp('fifty', 'Fifty episodes', 'Finish 50 episodes', i.episodes >= 50),
      Stamp('finisher', 'Series finished', 'Complete a whole series', i.seriesFinished >= 1),
      Stamp('streak3', 'Three-day streak', 'Open the app 3 days in a row', i.streak >= 3),
      Stamp('streak7', 'Seven-day streak', 'Open the app 7 days in a row', i.streak >= 7),
      Stamp('lv5', 'Level 5', 'Reach level 5', i.level >= 5),
      Stamp('lv10', 'Level 10', 'Reach level 10', i.level >= 10),
      Stamp('style', 'Styled', 'Support your companion with an accessory', i.accessoryXp > 0),
      Stamp('regular', 'Regular', 'Visit on 10 different days', i.visits >= 10),
    ];

int starsFor(List<Stamp> s) => s.where((e) => e.earned).length;

Future<List<Stamp>> loadStamps(LevelService svc, int streak, LevelBreakdown b,
    int seriesFinished, int episodes, int visits) async =>
    computeStamps(StampInput(
        episodes: episodes,
        streak: streak,
        level: b.level,
        visits: visits,
        accessoryXp: b.accessories,
        seriesFinished: seriesFinished));
