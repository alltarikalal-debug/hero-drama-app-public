import 'zt.dart';

/// The Chinese name of every catalogue genre, in the app's own words.
///
/// These are the terms `services/recommend.dart` already uses for the same
/// eight genres (its `kGenreEmotion`), so a chip and a recommendation card can
/// never name the same genre differently. The list is the API's whole genre
/// table - `backend/src/seed.js` seeds exactly these eight - so nothing here is
/// invented and nothing is missing.
const Map<String, String> genreZh = {
  'Romance': '心动',
  'Revenge': '热血',
  'CEO / Billionaire': '霸气',
  'Urban': '日常',
  'Fantasy': '奇幻',
  'Suspense': '紧张',
  'Kids / Family': '温馨',
  'Werewolf': '神秘',
};

/// A genre as the user should read it: Chinese under the zh locale, and the
/// name the API sent for everyone else. An unknown genre keeps its own name
/// rather than guessing a translation.
String genreLabel(String name) => zt(genreZh[name] ?? name, name);
