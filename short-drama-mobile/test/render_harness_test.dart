// Before/after harness for the visual repair queue.
//
// Each surface under repair is rendered at the widths the owner reviews, with
// the same widgets, the same data, the same theme and the same background, so a
// fix can be shown as one render before and one after.
//
// Real text and real pictures, because a pair made of grey boxes proves nothing:
//  - the app's own faces are loaded through FontLoader (Inter, Cinzel) plus a CJK
//    face for Chinese, since the test environment ships none;
//  - the app's theme is used, so plain Text widgets inherit Inter instead of the
//    test font (Ahem), which draws one box per glyph;
//  - network images are answered from a real PNG by a fake HTTP client, so a
//    poster is artwork rather than a broken-image placeholder.
//
// Run with: flutter test test/render_harness_test.dart --update-goldens
import 'dart:io';

import 'package:drama_now/models/drama/genre_model.dart';
import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/models/drama/short_item.dart';
import 'package:drama_now/presentation/drama/shorts_content.dart';
import 'package:drama_now/presentation/drama/widgets/genre_filter_chips.dart';
import 'package:drama_now/presentation/drama/widgets/ranking_list_tile.dart';
import 'package:drama_now/presentation/drama/widgets/series_poster_card.dart';
import 'package:drama_now/presentation/drama/widgets/viewer_badges_card.dart';
import 'package:drama_now/providers/drama/drama_providers.dart';
import 'package:drama_now/presentation/app_lock/app_lock_screen.dart';
import 'package:drama_now/presentation/match3/match3_screen.dart';
import 'package:drama_now/presentation/snake/snake_screen.dart';
import 'package:drama_now/theme/app_theme.dart';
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

SeriesModel _trial(String id, String title, {int poster = 7}) => SeriesModel(
      id: id,
      slug: id,
      title: title,
      // The offline demo library's own artwork, straight out of the asset
      // bundle: an "asset:" URL is served by Image.asset, so the test never
      // touches the network and the card shows a real poster.
      coverImageUrl: 'asset:assets/posters/p${poster.toString().padLeft(4, '0')}.jpg',
      trialSet: true,
    );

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

// ---------------------------------------------------------------- real fonts

Future<void> _loadFont(String family, List<String> paths) async {
  final loader = FontLoader(family);
  for (final p in paths) {
    final bytes = File(p).readAsBytesSync();
    loader.addFont(Future.value(ByteData.view(bytes.buffer)));
  }
  await loader.load();
}

Future<void> _loadFonts() async {
  await _loadFont('Inter', [
    'assets/fonts/Inter-Regular.ttf',
    'assets/fonts/Inter-Light.ttf',
    'assets/fonts/Inter-Medium.ttf',
    'assets/fonts/Inter-SemiBold.ttf',
    'assets/fonts/Inter-Bold.ttf',
    'assets/fonts/Inter-ExtraBold.ttf',
    'assets/fonts/Inter-Black.ttf',
  ]);
  await _loadFont('Cinzel', [
    'assets/fonts/Cinzel-Regular.ttf',
    'assets/fonts/Cinzel-Bold.ttf',
  ]);
  // The app bundles no CJK face (its fallback list names system faces), so the
  // Chinese frames use a system CJK face as a stand-in, exactly as the audit
  // frames do. Latin and Chinese are both real words, not boxes.
  await _loadFont('Noto Sans SC',
      ['/usr/share/fonts/truetype/droid/DroidSansFallbackFull.ttf']);
  // Material icons are a font too: without it every Icon paints as a box.
  final icons = File(
      '/home/sandbox/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (icons.existsSync()) {
    await _loadFont('MaterialIcons', [icons.path]);
  }
}

// ------------------------------------------------------------ poster art

const _posterA =
    'iVBORw0KGgoAAAANSUhEUgAAADwAAABaCAIAAABrM6JiAAAB00lEQVR42tXCCWsOAACA4fdH7LD7+Da7'
    'Z5tv932RJIkkSZJEkiRJIkmSJBEza2aYrZlhhm3WHDlz5sqZK2eunLnid7xPD/+GRunyd7Belz8Ddbr8'
    '7qvT5dfRWl1+9tbq8qOnRpfvB2t0+dZdrcvXripdvnRW6fK5o1KXT+2Vunxsq9Dlw+4KXd63luvyrqVc'
    'l7fNZbq8aSrV5XVjqS6vGkp0ebmlRJcXm4t1eb6pWJdnG4t0ebqhUJcn6wt1ebyuQJdHawt0ebgmX5cH'
    'q/N1ub8qqMu9lUFd7q4Yqcud5Xm63F6Wp8utpbm63FySq8uNxTm6XF+Uo8u1hSN0ubogW5cr87N1uTwv'
    'S5dLc7N0uTgnU5cLszN1OT8rQ5dzMzN0OTsjXZcz09N0OT0tTZdTU1N1OTklVZcTk1N0GZqUosvgxOG6'
    'HJ+QrMvA+GRd+scl6dI3NkmXY2MCuhwZHdCltz5Rl8O1ibr0VCfocqgyXpcDFfG6dJfF6bK/JE6XrqJY'
    'XfYVxOrSGYzRpSMvWpf2nGhd9mZH6dKWGaXLnvRIXXalRerSmhKhy87kCF1aAsN02ZEQrktzXLguTTFh'
    'umyPCtOlMSJUl23hobo0hIbosjUkRPc/7vnuQdNkaqkAAAAASUVORK5CYII=';

const _posterB =
    'iVBORw0KGgoAAAANSUhEUgAAADwAAABaCAIAAABrM6JiAAABK0lEQVR42u3Oa1KCYACG0fd3lmUiCiII'
    'Cl5Ky8rKahHAx7X9L8RdMPPMMHMWcLS1UhxtrBSHmU4mKQ40bac4iu0UR/E0xWGm17MMp093ll45GQ40'
    '7WY4itwMR9E8w2GmQy/H6dOdpZeLHAea9nMcBX6OoyDIcZhpf2lwoOnQ4GgRGhxoOjI48iKDI29lcJjp'
    '+brAgabjAkduXOBA00mBIycpcORsChxmerYtcaDpXYmj6a7E0XRf4jDT9r7Ekf1U4jDTk+cKB5o+VDiy'
    'DhWOrGOFw0yPjxWOxi8VDjP9+FrjQNOnGkejU42j0VuNw0w/vNc4fbqz9P1HgwNNnxscDc8NjoafDQ4z'
    'fffV4PTpztK33y0ONH1pcTS4tDga/LQ4zPTNb4sDTf/941wBZIQ91WtfiY0AAAAASUVORK5CYII=';

// ------------------------------------------------------------------- surface

Widget _app(Widget child,
    {required Alignment align, Widget? background}) {
  return Sizer(
    builder: (_, __, ___) => MaterialApp(
      theme: AppTheme.darkTheme,
      home: Scaffold(
        body: Stack(children: [
          if (background != null) Positioned.fill(child: background),
          Align(alignment: align, child: child),
        ]),
      ),
    ),
  );
}

/// A whole screen, at its own background, the way the app shows it.
Widget _screen(Widget child) => Sizer(
      builder: (_, __, ___) => MaterialApp(
        theme: AppTheme.darkTheme,
        // A Scaffold, for the same reason the app has one: it is what gives a
        // plain Text the theme's text style. Without it every run fell back to
        // the test font and painted a box.
        home: Scaffold(body: child),
      ),
    );

Future<void> _size(WidgetTester t, double w) async {
  t.view.physicalSize = Size(w, w * 1.7);
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
}

Future<void> _shot(WidgetTester t, String name) async {
  await t.pump(const Duration(milliseconds: 400));
  await expectLater(
      find.byType(MaterialApp), matchesGoldenFile('goldens/visual/$name.png'));
}

void main() {
  setUpAll(_loadFonts);
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  for (final w in _widths) {
    final px = w.toInt();

    testWidgets('level line $px', (t) async {
      await _size(t, w);
      await t.pumpWidget(ProviderScope(
          child: _app(const ViewerBadgesCard(), align: Alignment.topCenter)));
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
        ),
      ));
      await _shot(t, 'shorts_$px');
    });

    testWidgets('genre filter row $px', (t) async {
      await _size(t, w);
      await t.pumpWidget(ProviderScope(
        overrides: [
          dramaGenresProvider.overrideWith((ref) async => _genres),
        ],
        child: _app(const GenreFilterChips(), align: Alignment.topCenter),
      ));
      await _shot(t, 'chips_$px');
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
                    child: SeriesPosterCard(
                        series: _trial('t1', 'Bundled Trial One'))),
                const SizedBox(height: 12),
                RankingListTile(
                    rank: 1, series: _trial('t2', 'Bundled Trial Two')),
              ]),
            ),
            align: Alignment.topLeft,
          ),
        ));
        await _shot(t, 'trial_$px');
      });
    }
  }

  for (final w in const [320.0, 800.0]) {
    final px = w.toInt();

    testWidgets('snake ready $px', (t) async {
      SnakeScreen.animate = false;
      await _size(t, w);
      await t.pumpWidget(ProviderScope(child: _screen(const SnakeScreen())));
      await _shot(t, 'snake_$px');
    });

    testWidgets('match3 $px', (t) async {
      await _size(t, w);
      await t.pumpWidget(ProviderScope(child: _screen(const Match3Screen())));
      await _shot(t, 'match3_$px');
    });

    testWidgets('app lock $px', (t) async {
      await _size(t, w);
      await t.pumpWidget(ProviderScope(child: _screen(const AppLockScreen())));
      await _shot(t, 'lock_$px');
    });
  }
}
