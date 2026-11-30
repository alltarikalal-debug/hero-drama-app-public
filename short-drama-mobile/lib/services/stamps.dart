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
      Stamp('first', '初看一集', '看完1集', i.episodes >= 1),
      Stamp('ten', '十集成印', '看完10集', i.episodes >= 10),
      Stamp('fifty', '五十集', '看完50集', i.episodes >= 50),
      Stamp('finisher', '追完一部', '完整看完一部剧', i.seriesFinished >= 1),
      Stamp('streak3', '连续三天', '连续3天打开应用', i.streak >= 3),
      Stamp('streak7', '连续七天', '连续7天打开应用', i.streak >= 7),
      Stamp('lv5', '五级', '达到5级', i.level >= 5),
      Stamp('lv10', '十级', '达到10级', i.level >= 10),
      Stamp('style', '装扮', '为伙伴添置一件饰品', i.accessoryXp > 0),
      Stamp('regular', '常客', '在10个不同的日子来访', i.visits >= 10),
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
const _sealTitles = ['新客', '常客', '剧迷', '行家', '大侠'];
String sealTitle(int stars) => _sealTitles[(stars ~/ 5).clamp(0, _sealTitles.length - 1)];
