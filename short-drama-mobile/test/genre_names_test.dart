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

  test('a card shows a mood word, never a genre word', () {
    // kGenreEmotion is a lazy top-level final: it captures whichever locale is
    // active the first time it is read, so this asserts membership rather than
    // an exact string.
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
      final shown = kGenreEmotion[genre];
      expect(shown, isNotNull);
      expect(shown, anyOf(genreMoodZh[genre], englishMoods[genre]),
          reason: 'card for $genre should read a mood word');
      if (genreZh[genre] != genreMoodZh[genre]) {
        expect(shown, isNot(genreZh[genre]),
            reason: 'card for $genre must not read as a genre name');
      }
    }
  });
}
