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
  if (r.nextInt(100) < 20) return BoxPrize('xp', 80, '金色宝箱 经验');
  return BoxPrize('xp', 30 + r.nextInt(31), '宝箱 经验');
}

/// Daily fortune stick (每日一签), tied to one series from [seriesIds].
class Fortune {
  const Fortune(this.level, this.text, this.seriesId);
  final String level;
  final String text;
  final String? seriesId;
}

const _fortunes = [
  ('上上签', '今日宜追剧，好运自来。'),
  ('上签', '一集未完，一集又起，福气正好。'),
  ('中上签', '慢慢看，故事自会给你答案。'),
  ('中签', '心静则剧好，今晚适合看完一部。'),
  ('小吉', '有缘人在下一集出现。'),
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
const kQuizQuestions = <(String, List<(String, String)>)>[
  ('你喜欢怎样的故事？', [('热血复仇', 'huoling'), ('月下深情', 'shenyue'), ('江湖潇洒', 'fengyu'), ('冰雪孤傲', 'xuelian'), ('金戈铁马', 'jinlei')]),
  ('周末晚上你会？', [('追完一整部', 'huoling'), ('安静看一集', 'shenyue'), ('出门走走', 'fengyu'), ('泡茶发呆', 'xuelian'), ('约朋友打擂台', 'jinlei')]),
  ('你最喜欢的颜色？', [('烈焰红', 'huoling'), ('月光蓝', 'shenyue'), ('樱花粉', 'fengyu'), ('冰雪白', 'xuelian'), ('黄金色', 'jinlei')]),
  ('遇到难题你会？', [('直接冲上去', 'huoling'), ('静静思考', 'shenyue'), ('随机应变', 'fengyu'), ('冷静分析', 'xuelian'), ('召集伙伴', 'jinlei')]),
  ('你想要怎样的陪伴？', [('热情鼓励', 'huoling'), ('温柔守候', 'shenyue'), ('轻松有趣', 'fengyu'), ('沉稳可靠', 'xuelian'), ('豪爽仗义', 'jinlei')]),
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
const kDanmakuPresets = [
  '😂', '😭', '❤️', '👏', '🔥', '太好看了', '加油', '心疼', '燃起来了', '泪目', '名场面', '期待下一集',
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
