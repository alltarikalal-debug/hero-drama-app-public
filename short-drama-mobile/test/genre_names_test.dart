import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/core/genre_names.dart';
import 'package:drama_now/core/zt.dart';
import 'package:drama_now/services/recommend.dart';

void main() {
  tearDown(() => ZT.code = 'en');

  test('the genre map and the mood map are two objects with two jobs', () {
    expect(identical(genreZh, genreMoodZh), isFalse,
        reason: 'one map doing both jobs is what made every Chinese chip a mood');
    expect(genreZh.keys.toSet(), genreMoodZh.keys.toSet());
    final differing =
        genreZh.keys.where((k) => genreZh[k] != genreMoodZh[k]).length;
    expect(differing, greaterThanOrEqualTo(7),
        reason: 'only Fantasy is both a genre word and a mood word');
  });

  test('a chip label is the genre word, never a mood word', () {
    ZT.code = 'zh';
    for (final genre in genreZh.keys) {
      expect(genreLabel(genre), genreZh[genre],
          reason: 'chip for $genre should read its genre name');
      if (genreZh[genre] != genreMoodZh[genre]) {
        expect(genreLabel(genre), isNot(genreMoodZh[genre]),
            reason: 'chip for $genre must not read as a mood');
      }
    }
    ZT.code = 'en';
    expect(genreLabel('Revenge'), 'Revenge');
  });

  test('an unknown genre keeps the name it arrived with', () {
    ZT.code = 'zh';
    expect(genreLabel('Documentary'), 'Documentary',
        reason: 'an English chip is honest; a guessed Chinese word is not');
    expect(genreLabel(''), '');
  });

  test('a card shows a mood word, never a genre word, in the language asked',
      () {
    // These moods used to be a top-level `final` map, so they captured whichever
    // language was active the first time any card read them and kept it for the
    // life of the process. The global is left at English here and every call
    // names the language it wants: a mood that goes back to reading the global
    // answers English to both lines and fails.
    ZT.code = 'en';
    const englishMoods = {
      'Romance': 'Heartbeat',
      'Revenge': 'Fierce',
      'CEO / Billionaire': 'Bold',
      'Urban': 'Everyday',
      'Fantasy': 'Magical',
      'Suspense': 'Tense',
      'Kids / Family': 'Warm',
      'Werewolf': 'Mysterious',
    };
    for (final genre in genreMoodZh.keys) {
      expect(genreEmotion(genre, localeName: 'zh'), genreMoodZh[genre],
          reason: 'the card for $genre should read its Chinese mood');
      expect(genreEmotion(genre, localeName: 'en'), englishMoods[genre],
          reason: 'the card for $genre should read its English mood');
      if (genreZh[genre] != genreMoodZh[genre]) {
        expect(genreEmotion(genre, localeName: 'en'), isNot(genreZh[genre]),
            reason: 'card for $genre must not read as a genre name');
      }
    }
    expect(genreEmotion('Documentary', localeName: 'zh'), isNull,
        reason: 'an unknown genre gets no mood word rather than a guess');
    expect(genreEmotion(null), isNull);
  });
}
