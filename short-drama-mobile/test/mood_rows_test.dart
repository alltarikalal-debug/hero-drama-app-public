// Items 6 and 7: the Discover intent rows and the duration/language/status
// filters, built from the catalogue fields only so they work offline.
import 'package:flutter_test/flutter_test.dart';

import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/services/discovery/mood_rows.dart';

SeriesModel s(
  String id, {
  int episodes = 40,
  bool completed = false,
  String language = 'en',
  List<String> dubs = const [],
  double rating = 0,
  int rank = 0,
  int ratings = 0,
  bool trial = false,
}) =>
    SeriesModel(
      id: id,
      slug: id,
      title: id,
      totalEpisodes: episodes,
      isCompleted: completed,
      language: language,
      dubLanguages: dubs,
      ratingAvg: rating,
      rankScore: rank,
      ratingCount: ratings,
      trialSet: trial,
    );

void main() {
  test('finish in an hour only lists series that actually fit', () {
    final short = s('short', episodes: 40); // 40 * 76s = 50 min
    final long = s('long', episodes: 80); // 101 min
    final none = s('none', episodes: 0);
    final rows = MoodRows.finishInAnHour([short, long, none]);
    expect(rows.map((e) => e.id), ['short']);
    expect(MoodRows.estimatedMinutes(short), 51);
    expect(MoodRows.estimatedMinutes(long), 101);
  });

  test('start here prefers the bundled trial sets and short runs, best rated', () {
    final trial = s('trial', episodes: 60, trial: true, rating: 7.5);
    final short = s('short', episodes: 8, rating: 8.9);
    final long = s('long', episodes: 80, rating: 9.9);
    final rows = MoodRows.startHere([trial, short, long]);
    expect(rows.map((e) => e.id), ['short', 'trial']);
  });

  test('top ten is ten at most, the catalogue rank first', () {
    final all = [
      for (var i = 0; i < 12; i++) s('s$i', rank: i, ratings: 100 - i),
      s('unranked', rank: 0, ratings: 999),
    ];
    final rows = MoodRows.topTen(all);
    expect(rows.length, 10);
    expect(rows.first.id, 's11');
  });

  test('an unranked tie breaks on rating count, not on nothing', () {
    // The API stopped sending viewCount; without a second key every unranked
    // series would come back in whatever order the list happened to hold.
    final few = s('few', ratings: 5);
    final many = s('many', ratings: 50);
    expect(MoodRows.topTen([few, many]).map((e) => e.id), ['many', 'few']);
    expect(MoodRows.topTen([many, few]).map((e) => e.id), ['many', 'few']);
  });

  test('empty rows are dropped, never drawn as a heading over nothing', () {
    expect(MoodRows.build([]), isEmpty);
    // One 3-episode trial series fits in an hour AND is a place to start, so
    // both rows are real; a row with nothing behind it is what gets dropped.
    final rows = MoodRows.build([s('only', episodes: 3, trial: true)]);
    expect(rows.map((r) => r.id), contains('start_here'));
    expect(rows.map((r) => r.id), contains('finish_in_an_hour'));
    expect(rows.every((r) => r.series.isNotEmpty), isTrue);
  });

  test('filters: duration, language (original or dub) and status', () {
    final en = s('en', episodes: 40, language: 'en');
    final arDub = s('arDub', episodes: 40, language: 'zh', dubs: ['ar']);
    final done = s('done', episodes: 40, completed: true);
    final all = [en, arDub, done];

    expect(MoodRows.filter(all, language: 'ar').map((e) => e.id), ['arDub']);
    expect(MoodRows.filter(all, completed: true).map((e) => e.id), ['done']);
    expect(MoodRows.filter(all, maxMinutes: 40), isEmpty);
    expect(MoodRows.filter(all, minMinutes: 40).length, 3);
    expect(MoodRows.filter(all).length, 3);
  });
}
