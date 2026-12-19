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

/// The ten stamps, in the language the caller is drawing.
///
/// Takes a localeName with the global as the fallback, the seasonTier shape:
/// the stamp book was built from the process-wide language, so a viewer who
/// switched read the old one until a restart. The pairs stay beside the counter
/// each stamp is earned from, which is where they belong - a stamp's title is
/// about its rule, not about the screen it lands on.
List<Stamp> computeStamps(StampInput i, {String? localeName}) {
  final zh = (localeName ?? ZT.code) == 'zh';
  return [
    Stamp('first', zh ? '初看一集' : 'First episode',
        zh ? '看完1集' : 'Watch 1 episode', i.episodes >= 1),
    Stamp('ten', zh ? '十集成印' : 'Ten episodes',
        zh ? '看完10集' : 'Watch 10 episodes', i.episodes >= 10),
    Stamp('fifty', zh ? '五十集' : 'Fifty episodes',
        zh ? '看完50集' : 'Watch 50 episodes', i.episodes >= 50),
    Stamp('finisher', zh ? '追完一部' : 'Finished a series',
        zh ? '完整看完一部剧' : 'Watch a whole series', i.seriesFinished >= 1),
    Stamp('streak3', zh ? '连续三天' : '3-day streak',
        zh ? '连续3天打开应用' : 'Open the app 3 days in a row', i.streak >= 3),
    Stamp('streak7', zh ? '连续七天' : '7-day streak',
        zh ? '连续7天打开应用' : 'Open the app 7 days in a row', i.streak >= 7),
    Stamp('lv5', zh ? '五级' : 'Level 5', zh ? '达到5级' : 'Reach level 5',
        i.level >= 5),
    Stamp('lv10', zh ? '十级' : 'Level 10', zh ? '达到10级' : 'Reach level 10',
        i.level >= 10),
    Stamp('style', zh ? '装扮' : 'Styled up',
        zh ? '为伙伴添置一件饰品' : 'Buy your companion an accessory',
        i.accessoryXp > 0),
    Stamp('regular', zh ? '常客' : 'Regular',
        zh ? '在10个不同的日子来访' : 'Visit on 10 different days', i.visits >= 10),
  ];
}

int starsFor(List<Stamp> s) => s.where((e) => e.earned).length;

Future<List<Stamp>> loadStamps(LevelService svc, int streak, LevelBreakdown b,
        int seriesFinished, int episodes, int visits,
        {String? localeName}) async =>
    computeStamps(
        StampInput(
            episodes: episodes,
            streak: streak,
            level: b.level,
            visits: visits,
            accessoryXp: b.accessories,
            seriesFinished: seriesFinished),
        localeName: localeName);

/// A title every 5 seals (cosmetic only), in the language the caller names.
///
/// The list used to be a top-level `final`, so it froze whichever language was
/// active the first time anything asked for a title.
String sealTitle(int stars, {String? localeName}) {
  final zh = (localeName ?? ZT.code) == 'zh';
  final titles = zh
      ? ['新客', '常客', '剧迷', '行家', '大侠']
      : ['Newcomer', 'Regular', 'Drama fan', 'Connoisseur', 'Legend'];
  return titles[(stars ~/ 5).clamp(0, titles.length - 1)];
}
