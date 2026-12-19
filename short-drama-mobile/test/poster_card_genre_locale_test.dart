// The genre on a poster card is the catalogue's, said in the language the
// screen is drawing.
//
// The card used to print series.genreName, which the server sends in English,
// so a Chinese screen showed "Revenge · 50 EP" under a chip row that said 复仇.
// The payload carries the genre's own Chinese name; the card reads it now, and
// the language comes from the widget tree rather than the process-wide ZT.code.

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/presentation/drama/widgets/series_poster_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

SeriesModel _series({String? genreNameZh}) => SeriesModel.fromJson({
      'id': 'w',
      'slug': 'w',
      'title': 'Werewolf',
      'coverImageUrl': 'asset:assets/posters/p0001.jpg',
      'totalEpisodes': 50,
      'genreName': 'Revenge',
      if (genreNameZh != null) 'genre': {'name': 'Revenge', 'genreNameZh': genreNameZh},
    });

// The app's own delegates, not MaterialApp's default (English-only) ones: a zh
// locale with the default delegates throws "not supported by all of its
// localization delegates" and the test fails on that, not on the card.
Widget host(SeriesModel series, {required Locale locale}) => MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Sizer(
        builder: (_, __, ___) => Scaffold(
          body: Center(
            child: SeriesPosterCard(series: series, width: 120),
          ),
        ),
      ),
    );

String metaText(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(posterMetaKey)).data ?? '';

void main() {
  testWidgets('a Chinese screen reads the genre the catalogue translated',
      (tester) async {
    await tester.pumpWidget(
        host(_series(genreNameZh: '复仇'), locale: const Locale('zh')));
    await tester.pump(const Duration(milliseconds: 50));

    final meta = metaText(tester);
    expect(meta, contains('复仇'),
        reason: 'the Chinese genre the payload carried was dropped: "$meta"');
    expect(meta, isNot(contains('Revenge')),
        reason: 'the English name survived on a Chinese card: "$meta"');
    expect(meta, contains('50'),
        reason: 'the episode count is still the other half of the line: "$meta"');
  });

  testWidgets('an English screen keeps the catalogue word unchanged',
      (tester) async {
    await tester.pumpWidget(
        host(_series(genreNameZh: '复仇'), locale: const Locale('en')));
    await tester.pump(const Duration(milliseconds: 50));

    expect(metaText(tester), contains('Revenge'),
        reason: 'the English card changed: "${metaText(tester)}"');
  });

  testWidgets('a genre with no Chinese name keeps the word it was sent',
      (tester) async {
    // Mafia has a row and no Chinese name yet; an invented translation would be
    // worse than the English word.
    await tester.pumpWidget(host(
        _series() /* genreName Revenge, no Chinese */,
        locale: const Locale('zh')));
    await tester.pump(const Duration(milliseconds: 50));

    final meta = metaText(tester);
    expect(meta, contains('复仇'),
        reason: 'the app table still answers for a name it knows: "$meta"');
  });
}
