import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/models/drama/catalogue_facets.dart';
import 'package:drama_now/models/drama/genre_model.dart';
import 'package:drama_now/presentation/drama/widgets/genre_filter_chips.dart';
import 'package:drama_now/presentation/onboarding/interest_picker_screen.dart';
import 'package:drama_now/providers/drama/drama_providers.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

// The four genres the bundled catalogue actually holds, in both languages.
// A Chinese screen that shows "Werewolf, Revenge, Kids / Family, Suspense" is
// the first thing a Chinese viewer reads, and it contradicts the home chips
// that already said 狼人, 复仇, 亲子, 悬疑 on the same screen.
const _zhNames = ['复仇', '悬疑', '亲子', '狼人'];
const _enNames = ['Revenge', 'Suspense', 'Kids / Family', 'Werewolf'];

// What the facets payload resolves to for those four genres. Built here rather
// than read from the mock API so a widget test carries no singleton state: the
// payload itself is checked by the first test below.
const _facetGenres = [
  GenreModel(id: 'genre-revenge', slug: 'revenge', name: 'Revenge', nameZh: '复仇'),
  GenreModel(id: 'genre-suspense', slug: 'suspense', name: 'Suspense', nameZh: '悬疑'),
  GenreModel(id: 'genre-kids', slug: 'kids-family', name: 'Kids / Family', nameZh: '亲子'),
  GenreModel(id: 'genre-werewolf', slug: 'werewolf', name: 'Werewolf', nameZh: '狼人'),
];
const _facets =
    CatalogueFacets(countries: ['en'], years: [], genres: _facetGenres);

Future<CatalogueFacets> _realFacets() async {
  SharedPreferences.setMockInitialValues({});
  final m = MockApi.instance;
  await m.ensureLoaded();
  final data = m.respond('GET', '/catalogue/facets', {})!['data'] as Map;
  return CatalogueFacets.fromJson(Map<String, dynamic>.from(data));
}

Widget _localised(Widget home, {required Locale locale}) => Sizer(
      builder: (_, __, ___) => MaterialApp(
        locale: locale,
        supportedLocales: const [Locale('en'), Locale('zh')],
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: home,
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the facets carry both names for every genre', () async {
    final f = await _realFacets();
    expect(f.genres, isNotEmpty);
    expect(f.genres.map((g) => g.label(false)).toSet(), _enNames.toSet());
    expect(f.genres.map((g) => g.label(true)).toSet(), _zhNames.toSet());
    // Nothing reaches the screen as a blank.
    for (final g in f.genres) {
      expect(g.label(true).trim(), isNotEmpty, reason: '${g.id} has no zh name');
      expect(g.label(false).trim(), isNotEmpty,
          reason: '${g.id} has no en name');
    }
  });

  test('a name missing in one language falls back to the other', () {
    // Only English in the payload: the built-in table supplies the Chinese.
    const enOnly = GenreModel(id: 'g1', slug: 'werewolf', name: 'Werewolf');
    expect(enOnly.label(true), '狼人');
    expect(enOnly.label(false), 'Werewolf');

    // Only Chinese in the payload: the English screen shows it rather than
    // an empty chip.
    const zhOnly = GenreModel(id: 'g2', slug: 'revenge', name: '', nameZh: '复仇');
    expect(zhOnly.label(true), '复仇');
    expect(zhOnly.label(false), '复仇');

    // A genre nobody translated keeps its own name - an English word is
    // honest, a guess is not.
    const untranslated =
        GenreModel(id: 'g3', slug: 'time-travel', name: 'Time Travel');
    expect(untranslated.label(true), 'Time Travel');
    expect(untranslated.label(false), 'Time Travel');
  });

  testWidgets('the first-run picker names genres in Chinese', (t) async {
    SharedPreferences.setMockInitialValues({});
    await t.pumpWidget(_localised(const InterestPickerScreen(facetsOverride: _facets),
        locale: const Locale('zh')));
    await t.pump(const Duration(milliseconds: 200));
    for (final z in _zhNames) {
      expect(find.text(z), findsOneWidget, reason: 'the picker is missing $z');
    }
    for (final e in _enNames) {
      expect(find.text(e), findsNothing, reason: 'the picker still says "$e"');
    }
  });

  testWidgets('the first-run picker is unchanged in English', (t) async {
    SharedPreferences.setMockInitialValues({});
    await t.pumpWidget(_localised(const InterestPickerScreen(facetsOverride: _facets),
        locale: const Locale('en')));
    await t.pump(const Duration(milliseconds: 200));
    for (final e in _enNames) {
      expect(find.text(e), findsOneWidget);
    }
    for (final z in _zhNames) {
      expect(find.text(z), findsNothing);
    }
  });

  testWidgets('Discover genre filters read Chinese under zh', (t) async {
    t.view.physicalSize = const Size(412, 900);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final container = ProviderContainer(overrides: [
      dramaGenresProvider.overrideWith((ref) async => _facetGenres),
    ]);
    addTearDown(container.dispose);
    await t.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: _localised(const Scaffold(body: GenreFilterChips()),
          locale: const Locale('zh')),
    ));
    await t.pump(const Duration(milliseconds: 200));
    for (final z in _zhNames) {
      expect(find.text(z), findsOneWidget, reason: 'the filter row is missing $z');
    }
    for (final e in _enNames) {
      expect(find.text(e), findsNothing, reason: 'the filter row still says "$e"');
    }
  });
}
