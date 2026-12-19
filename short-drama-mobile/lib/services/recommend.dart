import 'package:flutter/widgets.dart';

import '../core/genre_names.dart';
import '../core/zt.dart';
import '../l10n/app_localizations.dart';
/// Local recommendations and spoiler-free recap. Pure, no network.

/// The genre each character likes (matches the demo genres).
final kCharacterGenre = {
  'huoling': 'Revenge',
  'blaze': 'Revenge',
  'shenyue': 'Romance',
  'luna': 'Romance',
  'fengyu': 'Fantasy',
  'viper': 'Fantasy',
  'xuelian': 'Suspense',
  'frost': 'Suspense',
  'jinlei': 'CEO / Billionaire',
  'thunder': 'CEO / Billionaire',
};


/// Emotion words per genre (no plot, so no spoilers). The English half.
const kGenreEmotionEn = {
  'Romance': 'Heartbeat',
  'Revenge': 'Fierce',
  'CEO / Billionaire': 'Bold',
  'Urban': 'Everyday',
  'Fantasy': 'Magical',
  'Suspense': 'Tense',
  'Kids / Family': 'Warm',
  'Werewolf': 'Mysterious',
};

/// The mood word for a genre, in the language the caller is drawing.
///
/// This was a top-level `final` map built through the two-language helper, so
/// it captured whichever language was active the first time any card read it
/// and kept it for the life of the process. Same shape as seasonTier: the
/// caller names the locale, and the global is only the fallback for a caller
/// with no tree.
String? genreEmotion(String? genre, {String? localeName}) {
  if (genre == null) return null;
  return (localeName ?? ZT.code) == 'zh'
      ? genreMoodZh[genre]
      : kGenreEmotionEn[genre];
}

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
List<(String, int)> recapEmotions(List<RecItem> all, Set<String> finished,
    {String? localeName}) {
  final count = <String, int>{};
  for (final s in all) {
    if (!finished.contains(s.id)) continue;
    final e = genreEmotion(s.genre, localeName: localeName);
    if (e == null) continue;
    count[e] = (count[e] ?? 0) + 1;
  }
  final out = count.entries.map((e) => (e.key, e.value)).toList();
  out.sort((a, b) => b.$2.compareTo(a.$2));
  return out;
}

String recapLine(List<(String, int)> emotions, int seals,
    {String? localeName}) {
  final l10n = lookupAppLocalizations(Locale(localeName ?? ZT.code));
  if (seals == 0) return l10n.recapNoStamps;
  final top = emotions.isEmpty ? '' : emotions.first.$1;
  return top.isEmpty ? l10n.recapStampLine(seals) : l10n.recapStampLineTop(seals, top);
}

/// Defect 172b: "Pick for me" has to pick. Given whatever the caller has, this
/// returns the series to show and never null when there is anything to show:
/// with no character chosen (Classic mode) or no genre match, the first
/// unfinished item stands in, so the control always opens something instead of
/// silently doing nothing.
RecItem? pickForViewer({
  required List<RecItem> items,
  String? characterId,
  required Set<String> finished,
  DateTime? day,
}) {
  if (items.isEmpty) return null;
  if (characterId != null) {
    final id = recommendFor(characterId, items, finished, day: day);
    for (final it in items) {
      if (it.id == id) return it;
    }
  }
  for (final it in items) {
    if (!finished.contains(it.id)) return it;
  }
  return items.first;
}
