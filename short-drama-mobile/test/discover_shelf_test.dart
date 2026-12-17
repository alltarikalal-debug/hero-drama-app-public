// INST-10 Wave 1, batch 1: Discovery.
//
// What the Discover shelf and the poster tiles promise, pinned against the
// catalogue the app actually ships: every shelf entry is a real series, a
// genre grid may be empty without the shelf being dropped, a bilingual title
// is shown in one language, and every label on a poster tile comes from the
// series' own fields rather than from a placeholder.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drama_now/core/zt.dart';
import 'package:drama_now/models/drama/content_type.dart';
import 'package:drama_now/models/drama/home_section_model.dart';
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/presentation/drama/widgets/series_meta_label.dart';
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

  group('home shelves', () {
    test('every shelf carries only real catalogue entries', () async {
      final shelves = (await service.fetchHomeSections()).requireValue;
      expect(shelves, isNotEmpty);
      final ids = (MockApi.instance.respond('GET', '/series', {'limit': 1000})![
              'data']['series'] as List)
          .map((s) => '${(s as Map)['id']}')
          .toSet();
      var checked = 0;
      for (final shelf in shelves) {
        if (shelf.sectionType == SectionType.genreGrid) continue;
        expect(shelf.items, isNotEmpty, reason: '${shelf.id} came back empty');
        for (final s in shelf.items) {
          expect(ids.contains(s.id), isTrue,
              reason: '${shelf.id} points at a series outside the catalogue: '
                  '${s.id}');
          checked++;
        }
      }
      expect(checked, greaterThan(0));
    });

    test('a shelf keeps the type the server declared', () {
      SectionType typeOf(String? raw) =>
          HomeSectionModel.fromJson({'id': 'x', 'sectionType': raw}).sectionType;
      expect(typeOf('featured_hero'), SectionType.featuredHero);
      expect(typeOf('vertical_grid'), SectionType.verticalGrid);
      expect(typeOf('continue_watching'), SectionType.continueWatching);
      expect(typeOf('nonsense'), SectionType.unknown);
      expect(typeOf(null), SectionType.unknown);
    });

    test('an empty shelf is dropped, but a genre grid is a menu and stays', () {
      HomeSectionModel shelf(SectionType type,
              {List<SeriesModel> items = const []}) =>
          HomeSectionModel(
              id: 's', slug: 's', title: 'T', sectionType: type, items: items);
      expect(shelf(SectionType.seriesCarousel).isEmpty, isTrue);
      expect(shelf(SectionType.genreGrid).isEmpty, isFalse);
      final one = SeriesModel.fromJson({'id': 'a', 'slug': 'a', 'title': 'A'});
      expect(shelf(SectionType.seriesCarousel, items: [one]).isEmpty, isFalse);
    });
  });

  group('titles', () {
    test('a bilingual catalogue title is shown in one language', () {
      const raw = '狼王双胞胎 / Wolf King Twins';
      final shown = HomeSectionModel.singleLanguageTitle(raw);
      expect(shown.contains(' / '), isFalse);
      expect(shown, ZT.code == 'zh' ? '狼王双胞胎' : 'Wolf King Twins');
    });

    test('a title with one half missing is left as it arrived', () {
      expect(HomeSectionModel.singleLanguageTitle('Plain Title'),
          'Plain Title');
      expect(HomeSectionModel.singleLanguageTitle(' / Only Right'),
          ' / Only Right');
      expect(HomeSectionModel.singleLanguageTitle('Only Left / '),
          'Only Left / ');
    });
  });

  group('poster tile labels', () {
    SeriesModel series(Map<String, dynamic> extra) => SeriesModel.fromJson({
          'id': 's1',
          'slug': 's1',
          'title': 'Title',
          ...extra,
        });

    test('episode count and completion decide the badge', () {
      final en = lookupAppLocalizations(const Locale('en'));
      expect(seriesEpisodesLabel(en, series({'totalEpisodes': 60})), '60 EP');
      expect(
          seriesEpisodesLabel(
              en, series({'totalEpisodes': 0, 'isCompleted': true})),
          'Completed');
      expect(
          seriesEpisodesLabel(
              en, series({'totalEpisodes': 0, 'isCompleted': false})),
          'Ongoing');
    });

    test('the meta line joins genre and count and skips what is missing', () {
      expect(series({'genreName': 'Romance', 'totalEpisodes': 60}).metaLine,
          'Romance · 60 EP');
      expect(series({'genreName': 'Romance'}).metaLine, 'Romance');
      expect(series({'totalEpisodes': 12}).metaLine, '12 EP');
      expect(series({}).metaLine, '');
    });

    test('view counts are compacted', () {
      expect(formatCount(950), '950');
      expect(formatCount(1000), '1.0K');
      expect(formatCount(23100), '23K');
      expect(formatCount(4821000), '4.8M');
      expect(formatCount(23000000), '23M');
    });

    test('a poster and a banner fall back to each other image', () {
      final coverOnly = series({'coverImageUrl': 'c.jpg'});
      expect(coverOnly.posterUrl, isNotNull);
      expect(coverOnly.bannerUrl, coverOnly.coverImageUrl);

      final heroOnly = series({'heroImageUrl': 'h.jpg'});
      expect(heroOnly.posterUrl, heroOnly.heroImageUrl);
      expect(heroOnly.bannerUrl, heroOnly.heroImageUrl);
    });

    test('a blank country is no country and a real one is upper-cased', () {
      expect(series({'country': '  '}).country, isNull);
      expect(series({'country': 'eg'}).country, 'EG');
      expect(series({}).country, isNull);
    });

    test('the genre arrives flat or nested', () {
      expect(series({'genreName': 'Werewolf'}).genreName, 'Werewolf');
      final nested = SeriesModel.fromJson({
        'id': 's',
        'slug': 's',
        'title': 'T',
        'Genre': {'name': 'Horror'},
      });
      expect(nested.genreName, 'Horror');
    });

    test('tags arrive as strings or as tag maps', () {
      final flat = SeriesModel.fromJson({
        'id': 's',
        'slug': 's',
        'title': 'T',
        'tags': ['a', 'b'],
      });
      expect(flat.tags, ['a', 'b']);
      final mapped = SeriesModel.fromJson({
        'id': 's',
        'slug': 's',
        'title': 'T',
        'SeriesTag': [
          {'tag': 'x'},
          {'tag': ''},
        ],
      });
      expect(mapped.tags, ['x']);
    });

    test('the title follows the interface language', () {
      final json = {
        'id': 's',
        'slug': 's',
        'title': 'Base',
        'titleZh': '中文名',
        'titleEn': 'English Name',
      };
      try {
        SeriesModel.preferredLang = 'en';
        expect(SeriesModel.fromJson(json).title, 'English Name');
        SeriesModel.preferredLang = 'zh';
        expect(SeriesModel.fromJson(json).title, '中文名');
      } finally {
        SeriesModel.preferredLang = 'en';
      }
    });

    test('a hex gradient parses and a broken one is no colour', () {
      expect(series({'gradientStart': '#FF8800'}).gradientStartColor,
          const Color(0xFFFF8800));
      expect(series({'gradientStart': 'nonsense'}).gradientStartColor, isNull);
      expect(series({}).gradientEndColor, isNull);
    });
  });
}
