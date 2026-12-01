import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';
import 'package:drama_now/presentation/onboarding/interest_picker_screen.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/services/interest_prefs.dart';
import 'package:drama_now/models/drama/catalogue_facets.dart';
import 'package:drama_now/models/drama/genre_model.dart';

const _facets = CatalogueFacets(
  countries: ['en'],
  years: ['2025'],
  genres: [
    GenreModel(id: 'genre-romance', slug: 'romance', name: 'Romance'),
    GenreModel(id: 'genre-revenge', slug: 'revenge', name: 'Revenge'),
  ],
);

Widget _app() => Sizer(
      builder: (c, o, d) => MaterialApp(
        home: const InterestPickerScreen(facetsOverride: _facets),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('catalogue facets only list values the catalogue holds', () async {
    SharedPreferences.setMockInitialValues({});
    final m = MockApi.instance;
    await m.ensureLoaded();
    final f = m.respond('GET', '/catalogue/facets', {})!['data'];
    expect((f['countries'] as List), isNotEmpty);
    expect((f['years'] as List), isNotEmpty);
    expect((f['genres'] as List), isNotEmpty);
  });

  testWidgets('interest picker is skippable and marks itself done', (t) async {
    SharedPreferences.setMockInitialValues({});
    await t.pumpWidget(_app());
    await t.pump(const Duration(milliseconds: 100));
    expect(find.text('What do you like?'), findsOneWidget);
    expect(find.byKey(const Key('interests_skip')), findsOneWidget);
    expect(await t.runAsync(() => InterestPrefs.isDone()), false);
    await t.tap(find.byKey(const Key('interests_skip')));
    await t.pump(const Duration(milliseconds: 200));
    expect(await t.runAsync(() => InterestPrefs.isDone()), true);
    expect(await t.runAsync(() => InterestPrefs.genres()), isEmpty);
  });

  testWidgets('picking a genre and continuing saves it', (t) async {
    SharedPreferences.setMockInitialValues({});
    await t.pumpWidget(_app());
    await t.pump(const Duration(milliseconds: 200));
    final chips = find.byType(ChoiceChip);
    expect(chips, findsWidgets);
    await t.tap(chips.first);
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(find.byKey(const Key('interests_continue')));
    await t.pump(const Duration(milliseconds: 200));
    expect(await t.runAsync(() => InterestPrefs.isDone()), true);
    final saved = await t.runAsync(() => InterestPrefs.genres());
    expect(saved!.length, 1);
  });
}
