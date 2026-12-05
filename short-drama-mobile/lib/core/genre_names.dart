import 'zt.dart';

/// The Chinese name of every catalogue genre, for chip labels and for any
/// place a genre is named to the viewer.
///
/// These are genre words, not moods. A viewer reading 复仇 expects revenge
/// stories; 热血 is hot-blooded, which is a feeling and not a category, and
/// reading it in a chip reads as a machine guessing at Chinese. The list is the
/// API's whole genre table - `backend/src/seed.js` seeds exactly these eight -
/// so nothing here is invented and nothing is missing.
const Map<String, String> genreZh = {
  'Romance': '爱情',
  'Revenge': '复仇',
  'CEO / Billionaire': '霸总',
  'Urban': '都市',
  'Fantasy': '奇幻',
  'Suspense': '悬疑',
  'Kids / Family': '亲子',
  'Werewolf': '狼人',
};

/// The mood words the recommendation cards use for the same eight genres.
///
/// A second map with a second job, kept separate on purpose: a card says what a
/// genre feels like ("Fierce", "Warm", "Tense"), a chip says which genre it is.
/// These two lists used to be one map, so every Chinese chip read as a mood -
/// Revenge as 热血, Suspense as 紧张, Kids / Family as 温馨 - and none of them
/// was the genre's Chinese name. Do not merge them again: a mood word in a chip
/// is a wrong translation, and a genre word on a card gives away the tone the
/// card is there to hint at.
const Map<String, String> genreMoodZh = {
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
/// rather than guessing a translation - and it never falls back to a mood word,
/// because an English chip is honest and a wrong Chinese word is not.
String genreLabel(String name) => zt(genreZh[name] ?? name, name);
