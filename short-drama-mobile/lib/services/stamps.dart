import '../core/zt.dart';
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
      Stamp('first', zt('初看一集', 'First episode'), zt('看完1集', 'Watch 1 episode'), i.episodes >= 1),
      Stamp('ten', zt('十集成印', 'Ten episodes'), zt('看完10集', 'Watch 10 episodes'), i.episodes >= 10),
      Stamp('fifty', zt('五十集', 'Fifty episodes'), zt('看完50集', 'Watch 50 episodes'), i.episodes >= 50),
      Stamp('finisher', zt('追完一部', 'Finished a series'), zt('完整看完一部剧', 'Watch a whole series'), i.seriesFinished >= 1),
      Stamp('streak3', zt('连续三天', '3-day streak'), zt('连续3天打开应用', 'Open the app 3 days in a row'), i.streak >= 3),
      Stamp('streak7', zt('连续七天', '7-day streak'), zt('连续7天打开应用', 'Open the app 7 days in a row'), i.streak >= 7),
      Stamp('lv5', zt('五级', 'Level 5'), zt('达到5级', 'Reach level 5'), i.level >= 5),
      Stamp('lv10', zt('十级', 'Level 10'), zt('达到10级', 'Reach level 10'), i.level >= 10),
      Stamp('style', zt('装扮', 'Styled up'), zt('为伙伴添置一件饰品', 'Buy your companion an accessory'), i.accessoryXp > 0),
      Stamp('regular', zt('常客', 'Regular'), zt('在10个不同的日子来访', 'Visit on 10 different days'), i.visits >= 10),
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

/// A title every 5 seals (cosmetic only).
final _sealTitles = [zt('新客', 'Newcomer'), zt('常客', 'Regular'), zt('剧迷', 'Drama fan'), zt('行家', 'Connoisseur'), zt('大侠', 'Legend')];
String sealTitle(int stars) => _sealTitles[(stars ~/ 5).clamp(0, _sealTitles.length - 1)];
