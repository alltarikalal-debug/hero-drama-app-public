// What the first-run picker actually says.
//
// Two things on that screen read as a database rather than a choice: the
// country row printed ISO codes in capitals (BJ, CM, CN, KR, NG, TR, VN), and
// the Continue button was painted in the app's coin gold, which makes the
// primary action look like something the viewer pays for.
//
// This file pins both against the facets the live API returns today, in both
// languages, so a regression cannot come back quietly. The genre names are
// pinned as the catalogue sends them - "CEO" is the vocabulary this market
// uses for the genre, not a stray job title, and it stays.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/models/drama/catalogue_facets.dart';
import 'package:drama_now/models/drama/genre_model.dart';
import 'package:drama_now/presentation/onboarding/interest_picker_screen.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

/// The facets payload as the live API answered on 2026-12-18.
const _live = CatalogueFacets(
  countries: ['BJ', 'CM', 'CN', 'KR', 'NG', 'TR', 'VN'],
  years: [],
  genres: [
    GenreModel(id: 'genre-romance', slug: 'romance', name: 'Romance'),
    GenreModel(id: 'genre-thriller', slug: 'thriller', name: 'Thriller'),
    GenreModel(id: 'genre-revenge', slug: 'revenge', name: 'Revenge'),
    GenreModel(id: 'genre-ceo', slug: 'ceo', name: 'CEO'),
  ],
);

Future<void> _mount(WidgetTester t, Locale locale) async {
  SharedPreferences.setMockInitialValues({});
  t.view.physicalSize = const Size(360, 720);
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  await t.pumpWidget(Sizer(
    builder: (_, __, ___) => MaterialApp(
      locale: locale,
      supportedLocales: const [Locale('en'), Locale('zh')],
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: const InterestPickerScreen(facetsOverride: _live),
    ),
  ));
  for (var i = 0; i < 5; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('the country row reads as country names, not ISO codes',
      (t) async {
    await _mount(t, const Locale('en'));
    expect(find.text('Benin'), findsOneWidget);
    expect(find.text('Türkiye'), findsOneWidget);
    expect(find.text('Vietnam'), findsOneWidget);
    for (final code in _live.countries) {
      expect(find.text(code), findsNothing,
          reason: 'the picker still prints the ISO code $code');
    }
  });

  testWidgets('the country row is translated on a Chinese screen', (t) async {
    await _mount(t, const Locale('zh'));
    expect(find.text('中国'), findsOneWidget);
    expect(find.text('土耳其'), findsOneWidget);
  });

  testWidgets('the genres read as the catalogue names them', (t) async {
    await _mount(t, const Locale('en'));
    // "CEO" is what this market calls the genre and what the API sends; a
    // display rename here would be the app inventing vocabulary.
    for (final g in _live.genres) {
      expect(find.text(g.name), findsOneWidget,
          reason: 'the picker does not show the genre ${g.name}');
    }
  });

  testWidgets('the primary action is brand red, not coin gold', (t) async {
    await _mount(t, const Locale('en'));
    final button =
        t.widget<ElevatedButton>(find.byKey(const Key('interests_continue')));
    final bg = button.style?.backgroundColor?.resolve(<WidgetState>{});
    expect(bg, AppTheme.primaryRed,
        reason: 'the Continue button is not the brand red: $bg');
    expect(bg, isNot(AppTheme.brandGold),
        reason: 'the Continue button is painted in the coin colour, so a '
            'primary action reads as something the viewer pays for');
  });
}
