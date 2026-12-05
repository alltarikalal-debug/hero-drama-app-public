// Before/after harness for the wide-800 repair batch.
//
// Each surface under repair is rendered at the three widths the owner reviews,
// with the same widgets, the same data and the same background, so a fix can be
// shown as one render before and one after. The files land in test/goldens/ via
// `flutter test test/render_harness_test.dart --update-goldens`.
import 'dart:io';
import 'dart:typed_data';

import 'package:drama_now/models/drama/genre_model.dart';
import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/models/drama/short_item.dart';
import 'package:drama_now/presentation/drama/shorts_content.dart';
import 'package:drama_now/presentation/drama/widgets/genre_filter_chips.dart';
import 'package:drama_now/presentation/drama/widgets/ranking_list_tile.dart';
import 'package:drama_now/presentation/drama/widgets/series_poster_card.dart';
import 'package:drama_now/presentation/drama/widgets/viewer_badges_card.dart';
import 'package:drama_now/providers/drama/drama_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

const _widths = [320.0, 412.0, 800.0];

const _genres = [
  GenreModel(id: 'g1', slug: 'romance', name: 'Romance'),
  GenreModel(id: 'g2', slug: 'revenge', name: 'Revenge'),
  GenreModel(id: 'g3', slug: 'kids', name: 'Kids / Family'),
  GenreModel(id: 'g4', slug: 'ceo', name: 'CEO'),
  GenreModel(id: 'g5', slug: 'werewolf', name: 'Werewolf'),
];

const _short = ShortItem(
  episodeId: 'e1',
  seriesId: 's1',
  seriesTitle: 'Revenge of the CEO',
  episodeNumber: 1,
  title: 'Episode 1',
  likeCount: 0,
);

SeriesModel _trial(String id) => SeriesModel(
    id: id,
    slug: id,
    title: 'Bundled Trial $id',
    // No cover URL: a network image needs path_provider, which the test binding
    // does not provide, and the badge sits in the same place either way.
    trialSet: true);

/// A bright poster behind the Shorts overlay, the case the visual lane rendered.
const _brightPoster = DecoratedBox(
  decoration: BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFFFFC24B), Color(0xFFFF6B2C), Color(0xFFB3170E)],
    ),
  ),
  child: SizedBox.expand(),
);

Widget _app(Widget child,
    {required Alignment align, Widget? background}) {
  return Sizer(
      builder: (_, __, ___) => MaterialApp(
        home: Scaffold(
          body: Stack(children: [
            if (background != null) Positioned.fill(child: background),
            Align(alignment: align, child: child),
          ]),
        ),
      ),
    );
}

Future<void> _size(WidgetTester t, double w) async {
  t.view.physicalSize = Size(w, w * 1.7);
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
}

Future<void> _shot(WidgetTester t, String name) async {
  await t.pump(const Duration(milliseconds: 300));
  await expectLater(
      find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
}

/// The test environment ships no fonts, so text renders as boxes and a render
/// cannot show typography at all. Loading the bundled faces makes the shots
/// readable, which is the point of a before/after pair.
Future<void> _loadFonts() async {
  const families = {
    'Inter': [
      'assets/fonts/Inter-Regular.ttf',
      'assets/fonts/Inter-Medium.ttf',
      'assets/fonts/Inter-SemiBold.ttf',
      'assets/fonts/Inter-Bold.ttf',
      'assets/fonts/Inter-ExtraBold.ttf',
      'assets/fonts/Inter-Black.ttf',
      'assets/fonts/Inter-Light.ttf',
    ],
    'Cinzel': [
      'assets/fonts/Cinzel-Regular.ttf',
      'assets/fonts/Cinzel-Bold.ttf',
    ],
  };
  for (final e in families.entries) {
    final loader = FontLoader(e.key);
    for (final path in e.value) {
      final bytes = File(path).readAsBytesSync();
      loader.addFont(Future.value(ByteData.view(bytes.buffer)));
    }
    await loader.load();
  }
}

void main() {
  setUpAll(_loadFonts);
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  for (final w in _widths) {
    final px = w.toInt();

    testWidgets('level line $px', (t) async {
      await _size(t, w);
      await t.pumpWidget(ProviderScope(
          child: _app(const ViewerBadgesCard(),
              align: Alignment.topCenter)));
      await _shot(t, 'level_$px');
    });

    testWidgets('shorts overlay $px', (t) async {
      await _size(t, w);
      await t.pumpWidget(ProviderScope(
          child: _app(
        ShortFeedCard(
          item: _short,
          liked: false,
          likeCount: 0,
          muted: false,
          onLike: () {},
          onToggleMute: () {},
          onWatchFull: () {},
        ),
        align: Alignment.bottomCenter,
        background: _brightPoster,
      )));
      await _shot(t, 'shorts_$px');
    });

    if (w == 320 || w == 800) {
      testWidgets('trial badge surfaces $px', (t) async {
        await _size(t, w);
        await t.pumpWidget(ProviderScope(
          child: _app(
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                SizedBox(
                    width: 150,
                    child: SeriesPosterCard(series: _trial('t1'))),
                const SizedBox(height: 12),
                RankingListTile(rank: 1, series: _trial('t2')),
              ]),
            ),
            align: Alignment.topLeft,
          ),
        ));
        await _shot(t, 'trial_$px');
      });
    }

    testWidgets('genre filter row $px', (t) async {
      await _size(t, w);
      await t.pumpWidget(ProviderScope(
        overrides: [
          dramaGenresProvider.overrideWith((ref) async => _genres),
        ],
        child:
            _app(const GenreFilterChips(), align: Alignment.topCenter),
      ));
      await _shot(t, 'chips_$px');
    });
  }
}
