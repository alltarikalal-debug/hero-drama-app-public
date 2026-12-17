// INST-10 Wave 1, batch 1: Search.
//
// The search screen's contract with the catalogue: an empty box never costs a
// request, a query is trimmed before it is sent, a hit really does carry the
// words that were typed, the sort that the server applied comes back on the
// page, and the suggestion strip stays inside the dashboard's own limits.
//
// The provider half pins the wiring the screen depends on: a new query and a
// new sort each re-run the search, and clearing the box empties it again.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/providers/drama/drama_providers.dart';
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

  group('the query', () {
    test('an empty or whitespace query never reaches the catalogue', () async {
      for (final q in ['', '   ', '\n\t']) {
        final page = (await service.searchSeries(q)).requireValue;
        expect(page.series, isEmpty, reason: 'query "$q" searched anyway');
        expect(page.suggestions, isEmpty);
      }
    });

    test('a query is trimmed before it is sent', () async {
      final padded = (await service.searchSeries('  wolf  ')).requireValue;
      final bare = (await service.searchSeries('wolf')).requireValue;
      expect(bare.series, isNotEmpty);
      expect(padded.series.map((s) => s.id).toList(),
          bare.series.map((s) => s.id).toList());
    });

    test('a word from a title finds that series', () async {
      final page = (await service.searchSeries('wolf')).requireValue;
      expect(page.series, isNotEmpty);
      expect(page.series.any((s) => s.title.toLowerCase().contains('wolf')),
          isTrue,
          reason: 'no hit carries the word that was typed');
    });

    test('a Chinese title is searchable in Chinese', () async {
      final page = (await service.searchSeries('家有')).requireValue;
      expect(page.series, isNotEmpty);
    });

    test('a query that matches nothing comes back empty, not full', () async {
      final page =
          (await service.searchSeries('zzz-no-such-title-zzz')).requireValue;
      expect(page.series, isEmpty);
      expect(page.suggestions, isEmpty);
    });
  });

  group('sorting', () {
    test('the sort the server applied is reported on the page', () async {
      final page = (await service.searchSeries('a')).requireValue;
      expect([...HeroConfig.searchSorts, 'relevance'], contains(page.sort));
    });

    test('an unknown sort key falls back to relevance instead of failing',
        () async {
      final page =
          (await service.searchSeries('a', sort: 'by-vibes')).requireValue;
      expect(page.sort, 'relevance');
    });

    test('a sort the dashboard offers is honoured or reported honestly',
        () async {
      for (final key in HeroConfig.searchSorts) {
        final page = (await service.searchSeries('a', sort: key)).requireValue;
        expect(page.sort, key,
            reason: 'asked for "$key" and the page says "${page.sort}"');
      }
    });
  });

  group('suggestions', () {
    test('suggestions stay capped, unique and carry the query', () async {
      final page = (await service.searchSeries('a')).requireValue;
      if (!HeroConfig.searchSuggestionsEnabled) {
        expect(page.suggestions, isEmpty);
        return;
      }
      expect(page.suggestions.length,
          lessThanOrEqualTo(HeroConfig.searchMaxSuggestions));
      expect(page.suggestions.toSet().length, page.suggestions.length);
      for (final s in page.suggestions) {
        expect(s.toLowerCase().contains('a'), isTrue,
            reason: 'suggestion "$s" does not contain the query');
      }
    });
  });

  group('the provider the screen watches', () {
    test('the sort starts at the dashboard default', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(container.read(searchSortProvider), HeroConfig.searchDefaultSort);
      expect(container.read(searchQueryProvider), '');
    });

    test('a query change and a sort change both re-run the search', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final empty = await container.read(searchResultsProvider.future);
      expect(empty.series, isEmpty);

      container.read(searchQueryProvider.notifier).state = 'wolf';
      final hits = await container.read(searchResultsProvider.future);
      expect(hits.series, isNotEmpty);

      container.read(searchSortProvider.notifier).state = 'relevance';
      final sorted = await container.read(searchResultsProvider.future);
      expect([...HeroConfig.searchSorts, 'relevance'], contains(sorted.sort));

      container.read(searchQueryProvider.notifier).state = '';
      final cleared = await container.read(searchResultsProvider.future);
      expect(cleared.series, isEmpty);
    });
  });
}
