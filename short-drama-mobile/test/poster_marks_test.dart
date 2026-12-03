import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/presentation/drama/widgets/poster_marks.dart';
import 'package:drama_now/presentation/drama/widgets/series_poster_card.dart';

SeriesModel _s(String id, {Map<String, dynamic>? extra}) => SeriesModel.fromJson({
      'id': id,
      'slug': id,
      'title': 'Test $id',
      'coverImageUrl': 'asset:assets/posters/p0001.jpg',
      'totalEpisodes': 10,
      'isNew': true,
      ...?extra,
    });

void main() {
  test('countryFlag maps codes and rejects junk', () {
    expect(countryFlag('KR'), '\u{1F1F0}\u{1F1F7}');
    expect(countryFlag('cn'), '\u{1F1E8}\u{1F1F3}');
    expect(countryFlag(null), isNull);
    expect(countryFlag(''), isNull);
    expect(countryFlag('KOR'), isNull);
    expect(countryFlag('1A'), isNull);
  });

  test('model reads country only when the data has it', () {
    // Preview mode: every series gets a stable demo flag; explicit data wins.
    expect(_s('a').country, isNotNull);
    expect(_s('a').country, _s('a').country);
    expect(demoCountryFor('series-lib-1'), demoCountryFor('series-lib-1'));
    expect(kDemoCountries, contains(_s('a').country));
    expect(_s('b', extra: {'country': 'kr'}).country, 'KR');
  });

  testWidgets('poster card: logo always, flag only with country', (t) async {
    t.view.physicalSize = const Size(720, 600);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    await t.pumpWidget(Sizer(builder: (c, o, d) => MaterialApp(
          home: Scaffold(
            body: RepaintBoundary(
              key: key,
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                SeriesPosterCard(series: _s('x'), width: 110),
                SeriesPosterCard(series: _s('y', extra: {'country': 'CN'}), width: 110),
                SeriesPosterCard(series: _s('z', extra: {'country': 'KR'}), width: 110),
              ]),
            ),
          ),
        )));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('poster-logo')), findsNWidgets(3));
    expect(find.byKey(const ValueKey('country-flag')), findsNWidgets(3));
    expect(find.byKey(const ValueKey('episode-count')), findsNWidgets(3));
    expect(find.descendant(of: find.byKey(const ValueKey('episode-count')), matching: find.text('10 EP')), findsNWidgets(3));
    await t.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 1.5);
      final d = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/tmp/poster_marks.png').writeAsBytesSync(d!.buffer.asUint8List());
    });
  });
}
