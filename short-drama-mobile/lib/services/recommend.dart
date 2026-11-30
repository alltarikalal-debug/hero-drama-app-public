/// Local recommendations and spoiler-free recap. Pure, no network.

/// The genre each character likes (matches the demo genres).
const kCharacterGenre = {
  'huoling': 'Revenge',
  'shenyue': 'Romance',
  'fengyu': 'Fantasy',
  'xuelian': 'Suspense',
  'jinlei': 'CEO / Billionaire',
};

const kCharacterCn = {'huoling': '火铃', 'shenyue': '沈月', 'fengyu': '风羽', 'xuelian': '雪寒', 'jinlei': '金蕾'};

/// Emotion words per genre (no plot, so no spoilers).
const kGenreEmotion = {
  'Romance': '心动',
  'Revenge': '热血',
  'CEO / Billionaire': '霸气',
  'Urban': '日常',
  'Fantasy': '奇幻',
  'Suspense': '紧张',
  'Kids / Family': '温馨',
  'Werewolf': '神秘',
};

class RecItem {
  const RecItem(this.id, this.genre);
  final String id;
  final String? genre;
}

/// First series of the character's genre that is not already finished; else
/// the first unfinished one; else null. [day] rotates among matches so the
/// pick changes daily.
String? recommendFor(String charId, List<RecItem> all, Set<String> finished, {DateTime? day}) {
  final open = all.where((s) => !finished.contains(s.id)).toList();
  if (open.isEmpty) return null;
  final g = kCharacterGenre[charId];
  final match = open.where((s) => s.genre == g).toList();
  final pool = match.isNotEmpty ? match : open;
  final d = day ?? DateTime.now();
  return pool[(d.day + d.month) % pool.length].id;
}

/// Spoiler-free recap: emotion words with counts from finished series' genres.
List<(String, int)> recapEmotions(List<RecItem> all, Set<String> finished) {
  final count = <String, int>{};
  for (final s in all) {
    if (!finished.contains(s.id)) continue;
    final e = kGenreEmotion[s.genre];
    if (e == null) continue;
    count[e] = (count[e] ?? 0) + 1;
  }
  final out = count.entries.map((e) => (e.key, e.value)).toList();
  out.sort((a, b) => b.$2.compareTo(a.$2));
  return out;
}

String recapLine(List<(String, int)> emotions, int seals) {
  if (seals == 0) return '还没有印章。看完一部剧，这里会记下你的心情。';
  final top = emotions.isEmpty ? '' : emotions.first.$1;
  return '你已集齐 $seals 枚印章${top.isEmpty ? '' : '，最多的心情是「$top」'}。';
}
