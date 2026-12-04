// INST-10 Wave 1, batch 1: Series detail.
//
// The detail page is assembled from two calls - the series and its episode
// list - and the screen trusts that assembly: seasons derived from the
// episodes, related titles that never include the series itself, a resume
// point that only exists once something was watched, and an unknown id that
// is an honest empty answer instead of an error.

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/services/drama/drama_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final service = DramaService.instance;

  setUpAll(() async {
    await MockApi.instance.ensureLoaded();
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  String firstSeriesId() {
    final list = MockApi.instance.respond('GET', '/series', {'limit': 1})![
        'data']['series'] as List;
    return '${(list.first as Map)['id']}';
  }

  test('the detail is the series plus its own episode list', () async {
    final id = firstSeriesId();
    final detail = (await service.fetchSeriesDetail(id)).requireValue;
    expect(detail, isNotNull);
    expect(detail!.series.id, id);
    expect(detail.episodes, isNotEmpty);
    expect(detail.episodes.length, detail.series.totalEpisodes,
        reason: 'the page shows a different episode count than the series');
    expect(detail.episodes.every((e) => e.seriesId == id), isTrue);
  });

  test('seasons are derived from the episodes, not invented', () async {
    final id = firstSeriesId();
    final detail = (await service.fetchSeriesDetail(id)).requireValue;
    final seasons = detail!.seasons;
    expect(seasons, isNotEmpty);
    expect(seasons.first.id, '$id-s1');
    expect(seasons.map((s) => s.seriesId).toSet(), {id});
    expect(seasons.fold<int>(0, (sum, s) => sum + s.episodeCount),
        detail.episodes.length);
    final numbers = seasons.map((s) => s.seasonNumber).toList();
    expect(numbers, [...numbers]..sort(), reason: 'seasons out of order');
  });

  test('the standalone season call agrees with the detail page', () async {
    final id = firstSeriesId();
    final detail = (await service.fetchSeriesDetail(id)).requireValue;
    final seasons = (await service.fetchSeasons(id)).requireValue;
    expect(seasons.map((s) => s.id).toList(),
        detail!.seasons.map((s) => s.id).toList());
    expect(seasons.map((s) => s.episodeCount).toList(),
        detail.seasons.map((s) => s.episodeCount).toList());
  });

  test('related titles never include the series itself', () async {
    final id = firstSeriesId();
    final detail = (await service.fetchSeriesDetail(id)).requireValue;
    expect(detail!.related.any((r) => r.id == id), isFalse);
  });

  test('an unknown series id reaches the error state, not a blank page',
      () async {
    final result = await service.fetchSeriesDetail('no-such-series-id');
    expect(result.isFailure, isTrue,
        reason: 'a missing series must surface as a failure the screen can '
            'render with a retry, not as a silently empty detail');
    expect(result.valueOrNull, isNull);
  });

  test('a resume point is absent until something was watched', () async {
    final id = firstSeriesId();
    final detail = (await service.fetchSeriesDetail(id)).requireValue;
    expect(detail!.resumeEpisodeId, isNull);
    expect(detail.resumeEpisodeNumber, isNull);
  });

  test('episodes are numbered from 1 without gaps or repeats', () async {
    final id = firstSeriesId();
    final episodes = (await service.fetchEpisodes(id)).requireValue;
    expect(episodes.map((e) => e.episodeNumber).toList(),
        [for (var i = 1; i <= episodes.length; i++) i]);
    expect(episodes.map((e) => e.id).toSet().length, episodes.length);
  });

  test('an episode is found by id and never guessed', () async {
    final id = firstSeriesId();
    final episodes = (await service.fetchEpisodes(id)).requireValue;
    final target = episodes.last;

    final found =
        (await service.fetchEpisode(target.id, seriesId: id)).requireValue;
    expect(found?.id, target.id);
    expect(found?.episodeNumber, target.episodeNumber);

    final missing =
        (await service.fetchEpisode('not-an-episode', seriesId: id))
            .requireValue;
    expect(missing, isNull);

    final noSeries = (await service.fetchEpisode(target.id)).requireValue;
    expect(noSeries, isNull,
        reason: 'without a series the id alone must not resolve');
  });
}
