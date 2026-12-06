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

BoxPrize surpriseBox(String seriesId) {
  // Offline-honest: every prize is bonus XP (the only thing the app can grant
  // without a server). A golden box is rarer and bigger.
  final r = math.Random(seriesId.hashCode & 0x7fffffff);
  if (r.nextInt(100) < 20) return BoxPrize('xp', 80, zt('金色宝箱 经验', 'Golden chest XP'));
  return BoxPrize('xp', 30 + r.nextInt(31), zt('宝箱 经验', 'Chest XP'));
}

/// Daily fortune stick (每日一签), tied to one series from [seriesIds].
class Fortune {
  const Fortune(this.level, this.text, this.seriesId);
  final String level;
  final String text;
  final String? seriesId;
}

final _fortunes = [
  (zt('上上签', 'Great fortune'), zt('今日宜追剧，好运自来。', 'A good day to binge, luck will follow.')),
  (zt('上签', 'Good fortune'), zt('一集未完，一集又起，福气正好。', 'One episode ends, another begins. Perfect luck.')),
  (zt('中上签', 'Fair fortune'), zt('慢慢看，故事自会给你答案。', 'Take it slow, the story will give you answers.')),
  (zt('中签', 'Steady fortune'), zt('心静则剧好，今晚适合看完一部。', 'A calm mind enjoys drama more. Tonight suits finishing a series.')),
  (zt('小吉', 'Small luck'), zt('有缘人在下一集出现。', 'Someone special appears next episode.')),
];

Fortune fortuneFor(DateTime day, List<String> seriesIds) {
  final seed = day.year * 10000 + day.month * 100 + day.day;
  final r = math.Random(seed);
  final f = _fortunes[r.nextInt(_fortunes.length)];
  return Fortune(f.$1, f.$2,
      seriesIds.isEmpty ? null : seriesIds[r.nextInt(seriesIds.length)]);
}

/// Weekly quest: watch 3 series of a genre you have not watched much.
/// Genre rotates by ISO-ish week number.
String questGenre(DateTime day, List<String> genres) {
  if (genres.isEmpty) return '';
  final week = (day.difference(DateTime(day.year, 1, 1)).inDays ~/ 7);
  return genres[week % genres.length];
}

class Quest {
  const Quest(this.genre, this.progress, {this.target = 3});
  final String genre;
  final int progress;
  final int target;
  bool get done => progress >= target;
}

/// Taste quiz: 5 questions, each answer votes for a character id.
final kQuizQuestions = <(String, List<(String, String)>)>[
  (zt('你喜欢怎样的故事？', 'What kind of story do you like?'), [(zt('热血复仇', 'Fiery revenge'), 'huoling'), (zt('月下深情', 'Love under the moon'), 'shenyue'), (zt('江湖潇洒', 'Free-spirited adventure'), 'fengyu'), (zt('冰雪孤傲', 'Cold and proud'), 'xuelian'), (zt('金戈铁马', 'Epic battles'), 'jinlei')]),
  (zt('周末晚上你会？', 'On a weekend night you...'), [(zt('追完一整部', 'Finish a whole series'), 'huoling'), (zt('安静看一集', 'Watch one quiet episode'), 'shenyue'), (zt('出门走走', 'Go for a walk'), 'fengyu'), (zt('泡茶发呆', 'Make tea and daydream'), 'xuelian'), (zt('约朋友打擂台', 'Challenge friends in the arena'), 'jinlei')]),
  (zt('你最喜欢的颜色？', 'Your favourite colour?'), [(zt('烈焰红', 'Flame red'), 'huoling'), (zt('月光蓝', 'Moonlight blue'), 'shenyue'), (zt('樱花粉', 'Cherry pink'), 'fengyu'), (zt('冰雪白', 'Snow white'), 'xuelian'), (zt('黄金色', 'Gold'), 'jinlei')]),
  (zt('遇到难题你会？', 'Facing a problem, you...'), [(zt('直接冲上去', 'Charge right in'), 'huoling'), (zt('静静思考', 'Think quietly'), 'shenyue'), (zt('随机应变', 'Improvise'), 'fengyu'), (zt('冷静分析', 'Analyse calmly'), 'xuelian'), (zt('召集伙伴', 'Rally your friends'), 'jinlei')]),
  (zt('你想要怎样的陪伴？', 'What company do you want?'), [(zt('热情鼓励', 'Warm encouragement'), 'huoling'), (zt('温柔守候', 'Gentle presence'), 'shenyue'), (zt('轻松有趣', 'Light and fun'), 'fengyu'), (zt('沉稳可靠', 'Steady and reliable'), 'xuelian'), (zt('豪爽仗义', 'Generous and loyal'), 'jinlei')]),
];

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
/// A getter, not a final: zt() only knows the locale after the first frame,
/// so a final froze in English on a zh build (item 132).
List<String> get kDanmakuPresets => [
  '😂', '😭', '❤️', '👏', '🔥', zt('太好看了', 'So good'), zt('加油', 'Go'), zt('心疼', 'Heartbroken'), zt('燃起来了', 'So hyped'), zt('泪目', 'Tears'), zt('名场面', 'Iconic scene'), zt('期待下一集', 'Can\'t wait for next'),
];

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
