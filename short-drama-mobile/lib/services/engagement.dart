import '../core/zt.dart';
import 'dart:math' as math;

/// Pure engagement rules (no UI, no network). Unit-tested.

/// Peak hour: one hour a day (chosen by day, or by the dashboard) where watch
/// points count double. Returns the start hour 19..22 for [day].
int peakHourFor(DateTime day, {int? override}) =>
    override ?? 19 + ((day.year * 372 + day.month * 31 + day.day) % 4);

double pointsMultiplier(DateTime now, {int? override}) =>
    now.hour == peakHourFor(now, override: override) ? 2.0 : 1.0;

/// Watch points granted for [minutes] watched, capped per day.
int watchPoints(int minutes, DateTime now,
    {int alreadyToday = 0, int dailyCap = 200, int? peakOverride}) {
  final raw = (minutes * 2 * pointsMultiplier(now, override: peakOverride)).round();
  final room = (dailyCap - alreadyToday).clamp(0, dailyCap);
  return raw.clamp(0, room);
}

/// Surprise box after finishing a series. Deterministic per series id.
class BoxPrize {
  const BoxPrize(this.kind, this.amount, this.label);
  final String kind; // xp
  final int amount;
  final String label;
}

BoxPrize surpriseBox(String seriesId, {String? localeName}) {
  // Offline-honest: every prize is bonus XP (the only thing the app can grant
  // without a server). A golden box is rarer and bigger.
  final zh = (localeName ?? ZT.code) == 'zh';
  final r = math.Random(seriesId.hashCode & 0x7fffffff);
  if (r.nextInt(100) < 20) {
    return BoxPrize('xp', 80, zh ? '金色宝箱 经验' : 'Golden chest XP');
  }
  return BoxPrize('xp', 30 + r.nextInt(31), zh ? '宝箱 经验' : 'Chest XP');
}

/// Daily fortune stick (每日一签), tied to one series from [seriesIds].
class Fortune {
  const Fortune(this.level, this.text, this.seriesId);
  final String level;
  final String text;
  final String? seriesId;
}

/// The five fortunes as (level zh, level en, text zh, text en).
///
/// Pairs, not resolved strings: this list used to be built through the helper
/// at first read, so it froze whichever language the app happened to start in
/// and kept it for the life of the process. The order is the draw order, and
/// the draw is seeded by the date, so a day still draws the same fortune it
/// drew before this change.
const _fortunes = <(String, String, String, String)>[
  ('上上签', 'Great fortune', '今日宜追剧，好运自来。', 'A good day to binge, luck will follow.'),
  ('上签', 'Good fortune', '一集未完，一集又起，福气正好。', 'One episode ends, another begins. Perfect luck.'),
  ('中上签', 'Fair fortune', '慢慢看，故事自会给你答案。', 'Take it slow, the story will give you answers.'),
  ('中签', 'Steady fortune', '心静则剧好，今晚适合看完一部。', 'A calm mind enjoys drama more. Tonight suits finishing a series.'),
  ('小吉', 'Small luck', '有缘人在下一集出现。', 'Someone special appears next episode.'),
];

Fortune fortuneFor(DateTime day, List<String> seriesIds, {String? localeName}) {
  final zh = (localeName ?? ZT.code) == 'zh';
  final seed = day.year * 10000 + day.month * 100 + day.day;
  final r = math.Random(seed);
  final f = _fortunes[r.nextInt(_fortunes.length)];
  return Fortune(zh ? f.$1 : f.$2, zh ? f.$3 : f.$4,
      seriesIds.isEmpty ? null : seriesIds[r.nextInt(seriesIds.length)]);
}

/// The Monday that starts the week [day] falls in, at local midnight.
///
/// The quest's week is a calendar week, Monday to Sunday. It used to be a
/// rolling 7-day block counted from 1 January, which in 2026 put the boundary
/// on a Thursday: the target and the progress reset in the middle of the week a
/// viewer was living in, and nothing on the screen said so. DateTime.weekday is
/// 1 for Monday, and the DateTime constructor normalises a negative day, so this
/// needs no duration arithmetic (which can land an hour either side of a DST
/// change and move the date).
DateTime questWeekStart(DateTime day) =>
    DateTime(day.year, day.month, day.day - (day.weekday - 1));

/// The week a quest belongs to, as one key: the Monday's date, `2026-11-30`.
///
/// Dated rather than numbered: a number needs a year and a rule beside it, and a
/// key that is a date cannot be read two ways. A device that stored a pick under
/// the old rolling key picks once more and then holds, because that key never
/// matches this one.
String questWeekKey(DateTime day) {
  final ws = questWeekStart(day);
  return '${ws.year}-${ws.month.toString().padLeft(2, '0')}-'
      '${ws.day.toString().padLeft(2, '0')}';
}

/// The Monday the rotation counts weeks from: 2024-01-01 was a Monday.
///
/// Counted in UTC so a daylight-saving change inside the interval cannot shave
/// an hour off the difference and land the count a week early.
final DateTime _questWeekEpoch = DateTime.utc(2024, 1, 1);

/// Weekly quest: watch 3 series of a genre you have not watched much.
/// Genre rotates by calendar week, so it moves on Monday and not before.
///
/// The list is the catalogue's genre **ids**, not their names: a quest keyed by
/// name is one rename - or one deleted genre row - away from quietly never
/// matching again, and the viewer would see a bar that never fills with no
/// reason given. An id survives a rename; the label is looked up for display.
String questGenre(DateTime day, List<String> genres) {
  if (genres.isEmpty) return '';
  final ws = questWeekStart(day);
  final weeks = DateTime.utc(ws.year, ws.month, ws.day)
      .difference(_questWeekEpoch)
      .inDays ~/ 7;
  return genres[weeks % genres.length];
}

/// The genre this week's quest points at, or null when nothing can fill it.
///
/// Two rules, both of them the owner's:
///
/// 1. Only genres that have at least one tagged series are in the running, so
///    the quest is fillable by construction. A genre with nothing behind it is
///    never chosen, and a catalogue with nothing tagged has no quest at all
///    rather than a bar frozen at 0/3 with no reason given.
/// 2. The choice is made once, at the first sighting of the week, and held:
///    [storedWeek] and [storedId] are this device's record of that choice. A
///    genre that becomes fillable on Wednesday does not move a target set on
///    Monday - a quest that changes its target mid-week is worse than one that
///    repeats.
String? questGenreForWeek({
  required DateTime day,
  required List<String> fillableIds,
  String? storedWeek,
  String? storedId,
}) {
  if (fillableIds.isEmpty) return null;
  if (storedWeek == questWeekKey(day) &&
      storedId != null &&
      storedId.isNotEmpty) {
    return storedId;
  }
  return questGenre(day, fillableIds);
}

class Quest {
  const Quest(this.genre, this.progress, {this.target = 3});
  final String genre;
  final int progress;
  final int target;
  bool get done => progress >= target;
}

/// Taste quiz: 5 questions, each answer votes for a character id.
///
/// A function, not a top-level `final`: the list was built through the helper
/// at first read, so it froze in the language the app started in - the same
/// shape as the fortune list above. The caller names the locale.
List<(String, List<(String, String)>)> quizQuestions({String? localeName}) {
  final zh = (localeName ?? ZT.code) == 'zh';
  return [
    (
      zh ? '你喜欢怎样的故事？' : 'What kind of story do you like?',
      [
        (zh ? '热血复仇' : 'Fiery revenge', 'huoling'),
        (zh ? '月下深情' : 'Love under the moon', 'shenyue'),
        (zh ? '江湖潇洒' : 'Free-spirited adventure', 'fengyu'),
        (zh ? '冰雪孤傲' : 'Cold and proud', 'xuelian'),
        (zh ? '金戈铁马' : 'Epic battles', 'jinlei'),
      ]
    ),
    (
      zh ? '周末晚上你会？' : 'On a weekend night you...',
      [
        (zh ? '追完一整部' : 'Finish a whole series', 'huoling'),
        (zh ? '安静看一集' : 'Watch one quiet episode', 'shenyue'),
        (zh ? '出门走走' : 'Go for a walk', 'fengyu'),
        (zh ? '泡茶发呆' : 'Make tea and daydream', 'xuelian'),
        (zh ? '约朋友打擂台' : 'Challenge friends in the arena', 'jinlei'),
      ]
    ),
    (
      zh ? '你最喜欢的颜色？' : 'Your favourite colour?',
      [
        (zh ? '烈焰红' : 'Flame red', 'huoling'),
        (zh ? '月光蓝' : 'Moonlight blue', 'shenyue'),
        (zh ? '樱花粉' : 'Cherry pink', 'fengyu'),
        (zh ? '冰雪白' : 'Snow white', 'xuelian'),
        (zh ? '黄金色' : 'Gold', 'jinlei'),
      ]
    ),
    (
      zh ? '遇到难题你会？' : 'Facing a problem, you...',
      [
        (zh ? '直接冲上去' : 'Charge right in', 'huoling'),
        (zh ? '静静思考' : 'Think quietly', 'shenyue'),
        (zh ? '随机应变' : 'Improvise', 'fengyu'),
        (zh ? '冷静分析' : 'Analyse calmly', 'xuelian'),
        (zh ? '召集伙伴' : 'Rally your friends', 'jinlei'),
      ]
    ),
    (
      zh ? '你想要怎样的陪伴？' : 'What company do you want?',
      [
        (zh ? '热情鼓励' : 'Warm encouragement', 'huoling'),
        (zh ? '温柔守候' : 'Gentle presence', 'shenyue'),
        (zh ? '轻松有趣' : 'Light and fun', 'fengyu'),
        (zh ? '沉稳可靠' : 'Steady and reliable', 'xuelian'),
        (zh ? '豪爽仗义' : 'Generous and loyal', 'jinlei'),
      ]
    ),
  ];
}

/// Most-voted character; ties go to the earliest answer given.
String quizResult(List<String> votes) {
  final count = <String, int>{};
  for (final v in votes) {
    count[v] = (count[v] ?? 0) + 1;
  }
  var best = '';
  var bestN = 0;
  for (final v in votes) {
    if (count[v]! > bestN) {
      best = v;
      bestN = count[v]!;
    }
  }
  return best;
}

/// Sparse danmaku: at most [maxLines] comments alive at once, preset only.
///
/// A function taking the locale: the getter it used to be read the global, so
/// it answered in whichever language the process happened to be in when it was
/// called rather than the one the layer is drawn in.
List<String> danmakuPresets({String? localeName}) {
  final zh = (localeName ?? ZT.code) == 'zh';
  return [
    '😂', '😭', '❤️', '👏', '🔥',
    zh ? '太好看了' : 'So good',
    zh ? '加油' : 'Go',
    zh ? '心疼' : 'Heartbroken',
    zh ? '燃起来了' : 'So hyped',
    zh ? '泪目' : 'Tears',
    zh ? '名场面' : 'Iconic scene',
    zh ? '期待下一集' : "Can't wait for next",
  ];
}

bool canShowDanmaku(int alive, {int maxLines = 2}) => alive < maxLines;

/// Watcher character: true when playback has passed one of the dashboard-set
/// [seconds] that has not fired yet. [fired] is updated in place.
bool watcherMomentReached(int posSeconds, List<int> seconds, Set<int> fired) {
  var hit = false;
  for (final s in seconds) {
    if (posSeconds >= s && fired.add(s)) hit = true;
  }
  return hit;
}
