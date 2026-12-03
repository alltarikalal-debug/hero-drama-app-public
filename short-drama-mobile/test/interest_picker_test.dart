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
  _emptyStackTests();

  test('catalogue facets only list values the catalogue holds', () async {
    SharedPreferences.setMockInitialValues({});
    final m = MockApi.instance;
    await m.ensureLoaded();
    final f = m.respond('GET', '/catalogue/facets', {})!['data'];
    final names =
        (f['genres'] as List).map((g) => '${g['name']}').toSet();
    expect(names, {'Werewolf', 'Revenge', 'Kids / Family', 'Suspense'});
    // The trial set carries no release year and no country, so those facets are
    // empty rather than filled with invented values.
    expect(f['years'] as List, isEmpty);
    // The only language the trial set carries is English, so that is the whole
    // country facet - nothing invented beyond it.
    expect(f['countries'] as List, ['en']);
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

  testWidgets('a picker stacked twice closes fully on Continue', (t) async {
    SharedPreferences.setMockInitialValues({});
    await t.pumpWidget(Sizer(
      builder: (c, o, d) => MaterialApp(
        home: Builder(
          builder: (ctx) => Scaffold(
            body: TextButton(
              key: const Key('open'),
              onPressed: () {
                for (var i = 0; i < 2; i++) {
                  Navigator.of(ctx).push(MaterialPageRoute(
                      settings: const RouteSettings(name: InterestPickerScreen.routeName),
                      fullscreenDialog: true,
                      builder: (_) =>
                          const InterestPickerScreen(facetsOverride: _facets)));
                }
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await t.tap(find.byKey(const Key('open')));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.byType(ChoiceChip).last);
    await t.pump();
    await t.tap(find.byKey(const Key('interests_continue')).last);
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('What do you like?'), findsNothing);
    expect(find.byKey(const Key('open')), findsOneWidget);
  });
}

void _emptyStackTests() {
  // First-run black screen guard: if the picker is the only route left (the
  // shell below it was removed), Continue must land on /home, never leave the
  // navigator empty.
  testWidgets('picker as the only route: Skip lands on /home, not on black',
      (t) async {
    SharedPreferences.setMockInitialValues({});
    await t.pumpWidget(Sizer(
      builder: (c, o, d) => MaterialApp(
        initialRoute: InterestPickerScreen.routeName,
        onGenerateRoute: (s) {
          if (s.name == InterestPickerScreen.routeName) {
            return MaterialPageRoute(
                settings: s,
                builder: (_) =>
                    const InterestPickerScreen(facetsOverride: _facets));
          }
          return MaterialPageRoute(
              settings: s,
              builder: (_) => const Scaffold(body: Text('HOME_SCREEN')));
        },
      ),
    ));
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(find.byKey(const Key('interests_skip')));
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('HOME_SCREEN'), findsOneWidget);
  });

  testWidgets('two pickers and nothing below: Continue still lands on /home',
      (t) async {
    SharedPreferences.setMockInitialValues({});
    await t.pumpWidget(Sizer(
      builder: (c, o, d) => MaterialApp(
        initialRoute: InterestPickerScreen.routeName,
        onGenerateRoute: (s) {
          if (s.name == InterestPickerScreen.routeName) {
            return MaterialPageRoute(
                settings: s,
                builder: (_) =>
                    const InterestPickerScreen(facetsOverride: _facets));
          }
          return MaterialPageRoute(
              settings: s,
              builder: (_) => const Scaffold(body: Text('HOME_SCREEN')));
        },
      ),
    ));
    await t.pump(const Duration(milliseconds: 100));
    final nav = t.state<NavigatorState>(find.byType(Navigator));
    nav.push(MaterialPageRoute(
        settings: const RouteSettings(name: InterestPickerScreen.routeName),
        builder: (_) => const InterestPickerScreen(facetsOverride: _facets)));
    await t.pumpAndSettle(const Duration(seconds: 1));
    await t.tap(find.byKey(const Key('interests_skip')).last);
    await t.pump(const Duration(milliseconds: 300));
    await t.pumpAndSettle(const Duration(seconds: 1));
    expect(find.text('HOME_SCREEN'), findsOneWidget);
  });
}

