import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/services/drama/series_suggestion.dart';
import 'package:flutter_test/flutter_test.dart';

SeriesModel _s(String id, {int views = 0}) => SeriesModel(
      id: id,
      slug: id,
      title: 'Title $id',
      totalEpisodes: 10,
      totalSeasons: 1,
      language: 'en',
      dubLanguages: const [],
      isVipOnly: false,
      isExclusive: false,
      isNew: false,
      isHot: false,
      isCompleted: true,
      isDubbed: false,
      viewCount: views,
      likeCount: 0,
      ratingAvg: 0,
      ratingCount: 0,
      rankScore: 0,
      isFeatured: false,
      sortOrder: 0,
      tags: const [],
    );

void main() {
  test('picks the first series that is not the one just finished', () {
    final list = [_s('a'), _s('b'), _s('c')];
    expect(pickNextSeries(list, 'a')?.id, 'b');
  });

  test('skips the finished series even when it tops the list', () {
    final list = [_s('a', views: 999), _s('b'), _s('c')];
    expect(pickNextSeries(list, 'a')?.id, 'b');
  });

  test('returns null when the genre holds only the finished series', () {
    expect(pickNextSeries([_s('a')], 'a'), isNull);
    expect(pickNextSeries(const [], 'a'), isNull);
  });
}
