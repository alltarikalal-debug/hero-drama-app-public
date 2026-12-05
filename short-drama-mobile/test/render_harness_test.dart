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

import 'package:drama_now/core/genre_names.dart';
import 'package:drama_now/core/zt.dart';
import 'package:drama_now/models/drama/genre_model.dart';
import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/models/drama/short_item.dart';
import 'package:drama_now/presentation/drama/my_list_content.dart';
import 'package:drama_now/presentation/drama/shorts_content.dart';
import 'package:drama_now/core/tab_router.dart';
import 'package:drama_now/presentation/drama/widgets/genre_filter_chips.dart';
import 'package:drama_now/presentation/drama/widgets/ranking_list_tile.dart';
import 'package:drama_now/presentation/drama/widgets/series_poster_card.dart';
import 'package:drama_now/presentation/drama/widgets/viewer_badges_card.dart';
import 'package:drama_now/providers/drama/drama_providers.dart';
import 'package:drama_now/presentation/app_lock/app_lock_screen.dart';
import 'package:drama_now/presentation/auth/login_screen.dart';
import 'package:drama_now/presentation/drama/widgets/featured_hero_card.dart';
import 'package:drama_now/presentation/app_lock/widgets/pin_dots.dart';
import 'package:drama_now/presentation/match3/match3_screen.dart';
import 'package:drama_now/presentation/drama/widgets/player/caption_sheet.dart';
import 'package:drama_now/presentation/drama/widgets/player/caption_overlay.dart';
import 'package:drama_now/presentation/drama/widgets/player/player_rail_button.dart';
import 'package:drama_now/presentation/missions/missions_screen.dart';
import 'package:drama_now/presentation/snake/snake_screen.dart';
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/providers/app/locale_provider.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:drama_now/widgets/main_tab_bar.dart';
import 'package:provider/provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'support/render_fonts.dart';

const _widths = [320.0, 412.0, 800.0];

const _genres = [
  GenreModel(id: 'g1', slug: 'romance', name: 'Romance'),
  GenreModel(id: 'g2', slug: 'revenge', name: 'Revenge'),
  GenreModel(id: 'g3', slug: 'kids', name: 'Kids / Family'),
  GenreModel(id: 'g4', slug: 'ceo', name: 'CEO / Billionaire'),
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
      coverImageUrl:
          'asset:assets/posters/p${poster.toString().padLeft(4, '0')}.jpg',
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

// ------------------------------------------------------------ poster art

// ------------------------------------------------------------------- surface

/// The same surface as [_app], with the system font at 200%.
/// Every text rect on screen, checked against the screen itself.
///
/// The harness could not see a whole class of defect: a widget that is clipped
/// by its parent raises no RenderFlex overflow, so text can be cut off by the
/// screen edge while every assertion passes (games audit items 26 and 27 at
/// 200%). This walks the text boxes and returns the ones that fall outside the
/// screen, with the rect and the screen size, so a test can fail on them.
///
/// NEXT (not built): this sees a rect that leaves the screen, not glyphs
/// clipped inside a box that is still in bounds. Match3's instruction line at
/// 200% is the second kind - its box is on screen and an ancestor's clip cuts
/// the text - so games item 27 is read-not-gated until the stronger assertion
/// exists: compare the laid-out text width against the width it was given.
List<String> outOfBoundsText(WidgetTester t) {
  final screen = t.view.physicalSize / t.view.devicePixelRatio;
  final bad = <String>[];
  for (final e in find.byType(Text).evaluate()) {
    final tw = e.widget as Text;
    final r = t.getRect(find.byElementPredicate((x) => x == e));
    if (r.left < -0.5 ||
        r.top < -0.5 ||
        r.right > screen.width + 0.5 ||
        r.bottom > screen.height + 0.5) {
      bad.add('"${tw.data}" ${r.left.toStringAsFixed(0)},'
          '${r.top.toStringAsFixed(0)} ${r.width.toStringAsFixed(0)}x'
          '${r.height.toStringAsFixed(0)} on ${screen.width.toStringAsFixed(0)}x'
          '${screen.height.toStringAsFixed(0)}');
    }
  }
  return bad;
}

/// How many characters of [full] a Text actually shows once it is laid out.
///
/// The title used to grow with the screen while its box stayed fixed, so a
/// wider card showed less of the same title. This measures what the user sees:
/// the longest prefix that still fits the box, ellipsis included.
/// How much of [full] the paragraph actually paints, read from the paragraph
/// itself.
///
/// An earlier version rebuilt a TextPainter from the style it found on the
/// widget and asked whether the string fit. That answered for a face the
/// render never used: it reported the same count at every width while the
/// frames plainly showed "Revenge Is..." at 320 and "Revenge..." at 412. The
/// RenderParagraph holds the resolved style, the resolved face and the real
/// line breaks, so its own hit-test is the honest count.
int visibleChars(WidgetTester t, String full) {
  final el = find.text(full).evaluate().first;
  final para = el.renderObject! as RenderParagraph;
  final size = para.size;
  final at =
      para.getPositionForOffset(Offset(size.width - 0.5, size.height - 0.5));
  return at.offset.clamp(0, full.length);
}

Widget _scaled(Widget child) => ProviderScope(
      child: Sizer(
        builder: (_, __, ___) => MaterialApp(
          theme: _theme(),
          builder: (context, c) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2.0)),
            child: c!,
          ),
          home: Scaffold(body: child),
        ),
      ),
    );

Widget _app(Widget child, {required Alignment align, Widget? background}) {
  return Sizer(
    builder: (_, __, ___) => MaterialApp(
      theme: _theme(),
      home: Scaffold(
        body: Stack(children: [
          if (background != null) Positioned.fill(child: background),
          Align(alignment: align, child: child),
        ]),
      ),
    ),
  );
}

/// The app leaves Chinese to the system's own CJK face, which a test
/// environment does not have: without this the zh frames draw every Chinese
/// character as a box. The family registered in support/render_fonts.dart is
/// named here as the fallback, the same way a phone supplies one.
/// NOTE (2026-12-05): the baselines for snake, match3, level and trial were
/// re-baselined in 07f1565 before the cause was known, and that was the right
/// call even though the history is not recoverable: the old baselines for
/// those screens were themselves painted in notdef boxes. 24d5476 had put the
/// CJK stand-in face first inside the Inter family, where it claimed
/// regular-weight Latin, so every body-weight string boxed while w600/w700
/// stayed legible; snake's own baseline was a wall of boxes. Taking the face
/// out of Inter (it now loads under its own family, which the app's fallback
/// list already names first) is what makes these screens readable. Do not
/// restore the older images: they show the bug, not the app.
ThemeData _theme() {
  final t = AppTheme.darkTheme;
  // The app leaves its body text to the platform's default face, and a test
  // environment's default face is Ahem, which draws one box per glyph. Naming
  // the app's own face here is what makes a plain Text render real words.
  return t.copyWith(
    textTheme: t.textTheme.apply(
        fontFamily: 'Inter', fontFamilyFallback: const ['Noto Sans SC']),
    primaryTextTheme: t.primaryTextTheme
        .apply(fontFamily: 'Inter', fontFamilyFallback: const ['Noto Sans SC']),
  );
}

/// A whole screen, at its own background, the way the app shows it.
Widget _screen(Widget child) => Sizer(
      builder: (_, __, ___) => MaterialApp(
        theme: _theme(),
        // A Scaffold, for the same reason the app has one: it is what gives a
        // plain Text the theme's text style. Without it every run fell back to
        // the test font and painted a box.
        home: Scaffold(body: child),
      ),
    );

Future<void> _size(WidgetTester t, double w) async {
  // ZT.code is a process-wide static that the app sets from its locale. A zh
  // test that sets it leaks into every later test in the same run, which is
  // how a snake frame came to render Chinese legend text in an English suite.
  // Every frame starts in English; the zh tests set it again themselves.
  ZT.code = 'en';
  t.view.physicalSize = Size(w, w * 1.7);
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
}

Future<void> _shot(WidgetTester t, String name) async {
  await t.pump(const Duration(milliseconds: 400));
  // Asset images decode off the frame loop. Without letting the real event
  // loop run for a moment, the capture can catch a poster still decoding and
  // the same frame differs by a few hundred pixels between two runs - which is
  // how poster200_320 came to fail against its own fresh baseline by 261 px.
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
  await t.pump(const Duration(milliseconds: 40));
  await expectLater(
      find.byType(MaterialApp), matchesGoldenFile('goldens/visual/$name.png'));
}

void main() {
  setUpAll(loadRenderFonts);

  // Audit 19: My List with nothing in it, both tabs. A fresh install lands here.
  for (final w in const [320.0, 412.0])
    testWidgets('my list empty ${w.toInt()}', (t) async {
      await _size(t, w);
      await t.pumpWidget(ProviderScope(
        overrides: [
          watchHistoryProvider.overrideWith((ref) async => const []),
          myListProvider.overrideWith((ref) async => const []),
        ],
        child: Sizer(
          builder: (_, __, ___) => MaterialApp(
            theme: _theme(),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(body: MyListContent()),
          ),
        ),
      ));
      await t.pump(const Duration(milliseconds: 300));
      // The empty state's text must stay inside the screen at both widths;
      // this replaces the one-off prints used to measure the tab label.
      expect(outOfBoundsText(t), isEmpty);
      await _shot(t, 'mylist_empty_${w.toInt()}');
      // The button must navigate: it asks the shell for the Discover tab.
      final asked = <int>[];
      TabRouter.register(asked.add);
      addTearDown(() => TabRouter.unregister(asked.add));
      await t.tap(find.byKey(const Key('mylist_browse_button')));
      expect(asked, [TabRouter.discover]);
    });

  // Audit 24: login at 320 and 412, 100% and 200%. Every frame is scrolled to
  // the bottom as well, because "Continue as Guest" lives below the fold.
  for (final w in const [320.0, 412.0])
    for (final sc in const [1.0, 2.0]) {
      final tag = '${w.toInt()}${sc == 2.0 ? '_200' : ''}';
      testWidgets('login $tag', (t) async {
        await _size(t, w);
        await t.pumpWidget(ProviderScope(
          child: Sizer(
            builder: (_, __, ___) => MaterialApp(
              theme: _theme(),
              builder: (context, c) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(sc)),
                child: c!,
              ),
              home: LoginScreen(actions: _FakeAuth()),
            ),
          ),
        ));
        await t.pump(const Duration(milliseconds: 300));
        final screen = t.view.physicalSize;
        for (final k in const ['auth_sign_in_button', 'auth_guest_button']) {
          final f = find.byKey(Key(k));
          if (f.evaluate().isEmpty) continue;
          final r = t.getRect(f);
          // ignore: avoid_print
          print('LOGIN $tag $k ${r.left.toStringAsFixed(0)},${r.top.toStringAsFixed(0)} '
              '${r.width.toStringAsFixed(0)}x${r.height.toStringAsFixed(0)} screen ${screen.width.toInt()}x${screen.height.toInt()}');
        }
        // The guest route is pinned below the scroll view: on screen at every
        // scale, whatever the form needs.
        final gf = t.getRect(find.byKey(const Key('auth_guest_button')));
        expect(gf.bottom, lessThanOrEqualTo(screen.height),
            reason: 'guest footer off screen at $tag: ${gf.bottom}');
        expect(gf.top, greaterThanOrEqualTo(0));
        if (sc == 1.0) {
          // Audit 24: at 100% the guest button is on the first screen, and the
          // sign-up link is one line, not "Create / one".
          final g0 = t.getRect(find.byKey(const Key('auth_guest_button')));
          expect(g0.bottom, lessThanOrEqualTo(screen.height),
              reason: 'Continue as Guest bottom ${g0.bottom} on ${screen.height}');
          // The question and its answer break at the "?", never "Create / one".
          final link = find.textContaining('Create one').evaluate().first.widget as Text;
          final lastLine = link.data!.split('\n').last;
          expect(lastLine.trim().contains(' '), isTrue,
              reason: 'orphan word in sign-up link: "${link.data}"');
        }
        await _shot(t, 'login_$tag');
        await t.drag(find.byType(Scrollable).first, const Offset(0, -2000));
        await t.pump(const Duration(milliseconds: 300));
        final g = find.byKey(const Key('auth_guest_button'));
        final r = t.getRect(g);
        // ignore: avoid_print
        print('LOGIN $tag scrolled guest ${r.left.toStringAsFixed(0)},${r.top.toStringAsFixed(0)} ${r.width.toStringAsFixed(0)}x${r.height.toStringAsFixed(0)}');
        await _shot(t, 'login_${tag}_bottom');
      });
    }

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

    // Audit 15b, the poster that actually matters: p0007 is the brightest in
    // the bundled catalogue, and mid-grey is the worst case for white text.
    if (w != 800)
      testWidgets('shorts scrim p0007 $px', (t) async {
        await _size(t, w);
        await t.pumpWidget(ProviderScope(
          child: Sizer(
            builder: (_, __, ___) => MaterialApp(
              theme: _theme(),
              home: Scaffold(
                body: Stack(fit: StackFit.expand, children: [
                  Image.asset('assets/posters/p0007.jpg', fit: BoxFit.cover),
                  shortsOverlayScrim,
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: ShortFeedCard(
                      item: _short,
                      liked: false,
                      likeCount: 0,
                      muted: false,
                      onLike: () {},
                      onToggleMute: () {},
                      onWatchFull: () {},
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ));
        await _shot(t, 'shorts_scrim_p0007_$px');
      });

    // Audit 15b: the episode line over a bright poster. The card alone (the
    // frame above) carries no scrim, because the scrim lives in the page
    // stack, so this frame is the card composited the way a phone shows it.
    // 320 and 412 only: 800 is frozen.
    if (w != 800)
      testWidgets('shorts scrim $px', (t) async {
        await _size(t, w);
        await t.pumpWidget(ProviderScope(
          child: Sizer(
            builder: (_, __, ___) => MaterialApp(
              theme: _theme(),
              home: Scaffold(
                body: Stack(fit: StackFit.expand, children: [
                  _brightPoster,
                  shortsOverlayScrim,
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: ShortFeedCard(
                      item: _short,
                      liked: false,
                      likeCount: 0,
                      muted: false,
                      onLike: () {},
                      onToggleMute: () {},
                      onWatchFull: () {},
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ));
        await _shot(t, 'shorts_scrim_$px');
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
      await t.pumpWidget(
          ProviderScope(child: _screen(const SnakeScreen(seed: 7))));
      for (final e in find.byType(Text).evaluate()) {
        final tw = e.widget as Text;
        final r = t.getRect(find.byElementPredicate((x) => x == e));
        // ignore: avoid_print
        print('GTEXT "${tw.data}" ${r.left.toStringAsFixed(0)},'
            '${r.top.toStringAsFixed(0)} ${r.width.toStringAsFixed(0)}x'
            '${r.height.toStringAsFixed(0)} size=${tw.style?.fontSize}');
      }
      for (final e in find
          .byElementPredicate((x) => x.widget.runtimeType.toString() == '_Joystick')
          .evaluate()) {
        final r = t.getRect(find.byElementPredicate((x) => x == e));
        // ignore: avoid_print
        print('GJOY ${r.left.toStringAsFixed(0)},${r.top.toStringAsFixed(0)} '
            '${r.width.toStringAsFixed(0)}x${r.height.toStringAsFixed(0)}');
      }
      // Audit 26: the close and pause buttons are 56 dp tap targets.
      for (final icon in [Icons.close_rounded, Icons.pause_rounded]) {
        final hit = t.getRect(find.byKey(ValueKey('snake_btn_${icon.codePoint}')));
        // ignore: avoid_print
        print('SNAKEBTN ${icon.codePoint} ${hit.width}x${hit.height} at ${hit.left},${hit.top}');
        expect(hit.width, greaterThanOrEqualTo(56));
        expect(hit.height, greaterThanOrEqualTo(56));
      }
      await _shot(t, 'snake_$px');
    });

    testWidgets('match3 $px', (t) async {
      await _size(t, w);
      await t.pumpWidget(
          ProviderScope(child: _screen(const Match3Screen(seed: 7))));
      for (final e in find.byType(Text).evaluate()) {
        final tw = e.widget as Text;
        final r = t.getRect(find.byElementPredicate((x) => x == e));
        // ignore: avoid_print
        print('GTEXT "${tw.data}" ${r.left.toStringAsFixed(0)},'
            '${r.top.toStringAsFixed(0)} ${r.width.toStringAsFixed(0)}x'
            '${r.height.toStringAsFixed(0)} size=${tw.style?.fontSize}');
      }
      for (final e in find
          .byElementPredicate((x) => x.widget.runtimeType.toString() == '_Joystick')
          .evaluate()) {
        final r = t.getRect(find.byElementPredicate((x) => x == e));
        // ignore: avoid_print
        print('GJOY ${r.left.toStringAsFixed(0)},${r.top.toStringAsFixed(0)} '
            '${r.width.toStringAsFixed(0)}x${r.height.toStringAsFixed(0)}');
      }
      final board = t.getRect(find.byType(AspectRatio).first);
      // ignore: avoid_print
      print('M3BOARD $px ${board.width.toStringAsFixed(1)}x${board.height.toStringAsFixed(1)} cell=${(board.width / 8).toStringAsFixed(1)}x${(board.height / 9).toStringAsFixed(1)} screenH=${t.view.physicalSize.height}');
      await _shot(t, 'match3_$px');
    });

    testWidgets('app lock $px', (t) async {
      await _size(t, w);
      await t.pumpWidget(ProviderScope(child: _screen(const AppLockScreen())));
      // Settle async state (biometric probe, scrollbar fade) so the frame
      // does not depend on which test ran before.
      await t.pumpAndSettle(const Duration(seconds: 1));
      await _shot(t, 'lock_$px');
    });

    testWidgets('hero title sits on the scrim $px', skip: w > 400, (t) async {
      await _size(t, w);
      final series = SeriesModel(
          id: 'h1',
          slug: 'h1',
          title: 'I Returned with the Wolf King\u2019s Twins',
          totalEpisodes: 60);
      await t.pumpWidget(Sizer(
        builder: (_, __, ___) => MaterialApp(
          theme: _theme(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
              body: Padding(
                  padding: const EdgeInsets.all(8),
                  child: FeaturedHeroCard(series: series))),
        ),
      ));
      await t.pumpAndSettle(const Duration(seconds: 1));
      final card = t.getRect(find.byType(FeaturedHeroCard));
      final title = t.getRect(find.text(series.title));
      final frac = (title.top - card.top) / card.height;
      // ignore: avoid_print
      print('HERO $px card=${card.height.toStringAsFixed(0)} titleTop=${frac.toStringAsFixed(2)} (scrim >= ${kHeroScrimFloor} from ${kHeroScrimSolidFrom})');
      // Measurement: the whole title sits below the point where the scrim has
      // reached its floor, so white text clears 4.5:1 on any art (0.6 black
      // over pure white is #666 = 5.7:1).
      expect(frac, greaterThanOrEqualTo(kHeroScrimSolidFrom));
      await _shot(t, 'hero_$px');
    });

    testWidgets('app lock four digits $px', skip: w > 400, (t) async {
      await _size(t, w);
      await t.pumpWidget(ProviderScope(child: _screen(const AppLockScreen())));
      for (final d in ['1', '2', '3', '4']) {
        await t.tap(find.text(d).first);
        await t.pump();
      }
      // 4 filled + 2 outlined optional slots, confirm enabled.
      final dots = find.descendant(
          of: find.byType(PinDots), matching: find.byType(Container));
      expect(dots, findsNWidgets(6));
      // Settle async state (biometric probe, scrollbar fade) so the frame
      // does not depend on which test ran before.
      await t.pumpAndSettle(const Duration(seconds: 1));
      await _shot(t, 'lock_four_$px');
    });

    testWidgets('app lock $px at 200%', (t) async {
      await _size(t, w);
      await t.pumpWidget(ProviderScope(
        child: Sizer(
          builder: (_, __, ___) => MaterialApp(
            theme: _theme(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2.0)),
              child: child!,
            ),
            home: const Scaffold(body: AppLockScreen()),
          ),
        ),
      ));
      // Settle async state (biometric probe, scrollbar fade) so the frame
      // does not depend on which test ran before.
      await t.pumpAndSettle(const Duration(seconds: 1));
      await _shot(t, 'lock200_$px');
      // Nothing may overflow at large text: the group scrolls instead.
      expect(t.takeException(), isNull);
    });

    testWidgets('app lock fills its screen $px', (t) async {
      await _size(t, w);
      await t.pumpWidget(ProviderScope(child: _screen(const AppLockScreen())));
      await t.pump(const Duration(milliseconds: 300));
      final icon = t.getRect(find.byIcon(Icons.lock_rounded));
      final forgot = t.getRect(find.byType(TextButton).last);
      final h = w * 1.7;
      final share = (forgot.bottom - icon.top) / h;
      // ignore: avoid_print
      print('LOCKSHARE $px group=${icon.top.toStringAsFixed(0)}..${forgot.bottom.toStringAsFixed(0)} of ${h.toStringAsFixed(0)} share=${share.toStringAsFixed(2)} k=${lockScale(w, h).toStringAsFixed(2)}');
      // A phone is unchanged (k = 1); a tablet's group takes at least 40% of
      // the height instead of ~33%, and the void above and below is equal.
      // NOTE: the 33% is a MEASUREMENT of the before frame (group 449..900 of
      // 1360), not a captured failure: this test calls lockScale, so it cannot
      // compile against the old layout. Until someone has seen it fail, treat
      // it as an assertion of the new behaviour, not a regression control.
      if (w >= 800) expect(share >= 0.40, isTrue, reason: 'group share $share');
      expect(((icon.top) - (h - forgot.bottom)).abs() < 12, isTrue,
          reason: 'group is centred');
    });
  }

  // The tab bar in Chinese, beside the English frames: the nav labels are the
  // tightest text in the app and the zh ones are not the same widths.
  for (final zw in const [320.0, 412.0]) {
    testWidgets('tab bar zh ${zw.toInt()}', (t) async {
      await _size(t, zw);
      ZT.code = 'zh';
      await t.pumpWidget(ChangeNotifierProvider<LocaleProvider>(
        create: (_) => LocaleProvider(),
        child: Sizer(
          builder: (_, __, ___) => MaterialApp(
            theme: _theme(),
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (context, child) {
              ZT.sync(context);
              return child!;
            },
            home: const Scaffold(
              body: Align(
                alignment: Alignment.bottomCenter,
                child: MainTabBar(currentIndex: 0, onTap: _ignore, isDark: true),
              ),
            ),
          ),
        ),
      ));
      for (final e in find.descendant(of: find.byType(MainTabBar), matching: find.byType(RichText)).evaluate()) {
        final rp = e.renderObject as RenderParagraph;
        // ignore: avoid_print
        print('TABLABEL zh ${rp.text.toPlainText()} w=${rp.size.width.toStringAsFixed(1)} h=${rp.size.height.toStringAsFixed(1)}');
      }
      await _shot(t, 'tabbar_zh_${zw.toInt()}');
    });
  }

  // shortDuration call-site sweep: every place a duration reaches the screen,
  // measured for wrapping. The audit only ever looked at the missions header.
  for (final w in const [320.0, 412.0])
    for (final loc in const ['en', 'zh'])
      testWidgets('reset label sweep ${w.toInt()} $loc', (t) async {
        await _size(t, w);
        if (loc == 'zh') ZT.code = 'zh';
        await t.pumpWidget(ProviderScope(
          child: Sizer(
            builder: (_, __, ___) => MaterialApp(
              theme: _theme(),
              locale: Locale(loc),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              builder: (context, child) {
                ZT.sync(context);
                return child!;
              },
              home: const Scaffold(body: MissionsScreen()),
            ),
          ),
        ));
        await t.pump(const Duration(milliseconds: 400));
        for (final e in t.allRenderObjects.whereType<RenderParagraph>()) {
          final txt = e.text.toPlainText();
          if (!(txt.contains('Resets in') || txt.contains('后重置'))) continue;
          final fs = e.text.style?.fontSize ?? 0;
          final lines = fs == 0 ? 0 : (e.size.height / (fs * 1.2)).round();
          // ignore: avoid_print
          print('RESET $w $loc "$txt" w=${e.size.width.toStringAsFixed(1)} '
              'h=${e.size.height.toStringAsFixed(1)} fs=$fs lines~$lines');
        }
      });

  // The caption sheet itself, at both phone width and tablet width: the panel
  // the owner asked about, not just the pill it produces.
  for (final w in const [320.0, 800.0])
    testWidgets('caption sheet ${w.toInt()}', (t) async {
      // 800 is a tablet: 800x1280, not 800x900. Sizer scales by the smaller
      // of width and height against its design size, so a short viewport made
      // every .sp unit in the panel shrink and read as controls that do not
      // scale.
      t.view.physicalSize = Size(w, w >= 800 ? 1280 : 640);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(Sizer(
        builder: (_, __, ___) => MaterialApp(
          theme: _theme(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            backgroundColor: Colors.black,
            body: Align(
              alignment: Alignment.bottomCenter,
              child: Container(
                decoration: const BoxDecoration(
                  color: Color(0xFF121212),
                  borderRadius:
                      BorderRadius.vertical(top: Radius.circular(20)),
                ),
                child: CaptionSheet(
                  // What the player actually offers after the supported-locale
                  // filter: the mock ships en, and ar is dropped.
                  langs: const ['orig', 'en'],
                  selectedLang: 'en',
                  selectedSize: 'medium',
                  selectedBg: 'dark',
                  langName: (c) => c.toUpperCase(),
                  onLang: (_) {},
                  onSize: (_) {},
                  onBg: (_) {},
                ),
              ),
            ),
          ),
        ),
      ));
      await t.pump(const Duration(milliseconds: 200));
      // ignore: avoid_print
      print('SCALE ${w.toInt()} 11sp=${(11.sp).toStringAsFixed(2)} '
          '13sp=${(13.sp).toStringAsFixed(2)} 2w=${(2.2.w).toStringAsFixed(2)}');
      for (final e in t.allRenderObjects.whereType<RenderParagraph>()) {
        final txt = e.text.toPlainText();
        if (txt.isEmpty) continue;
        // ignore: avoid_print
        print('SHEET ${w.toInt()} "$txt" w=${e.size.width.toStringAsFixed(1)} '
            'h=${e.size.height.toStringAsFixed(1)} '
            'fs=${e.text.style?.fontSize?.toStringAsFixed(2)}');
      }
      for (final e in find.byType(ChoiceChip).evaluate()) {
        final rb = e.renderObject! as RenderBox;
        final chip = e.widget as ChoiceChip;
        final lbl = (chip.label as Text).data;
        // ignore: avoid_print
        print('CHIP ${w.toInt()} $lbl '
            'w=${rb.size.width.toStringAsFixed(1)} '
            'h=${rb.size.height.toStringAsFixed(1)} '
            'sel=${chip.selected}');
      }
      await _shot(t, 'caption_sheet_${w.toInt()}');
    });

  // Item 37: the caption background, three steps. Rendered over a mid-grey
  // frame because that is where a caption has to hold up: white on a bright
  // picture is the case that fails.
  for (final bg in const ['none', 'light', 'dark'])
    testWidgets('caption background 320 $bg', (t) async {
      await _size(t, 320);
      const cue = 'You think you can walk into my house and take what is mine?';
      await t.pumpWidget(Sizer(
        builder: (_, __, ___) => MaterialApp(
          theme: _theme(),
          home: Scaffold(
            body: Stack(
              children: [
                Positioned.fill(
                  child: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFFBFB4A6), Color(0xFF6E6459)],
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: CaptionOverlay(
                    key: const Key('pill'),
                    text: cue,
                    fontSize: 16,
                    background: bg,
                  ),
                ),
              ],
            ),
          ),
        ),
      ));
      await t.pump(const Duration(milliseconds: 200));
      final rp = t
          .renderObject<RenderParagraph>(find.descendant(
              of: find.byKey(const Key('pill')), matching: find.byType(RichText)))
          ;
      // ignore: avoid_print
      print('CAPBG $bg textColor=${rp.text.style?.color} '
          'shadow=${rp.text.style?.shadows?.length} '
          'w=${rp.size.width.toStringAsFixed(1)} h=${rp.size.height.toStringAsFixed(1)}');
      await _shot(t, 'caption_bg_320_$bg');
    });

  // Item 39: the caption column against the rail. With the chrome up the pill
  // clears the rail; with it hidden the rail is gone and the pill takes the
  // width back. Measured as the pill's own box and its gap to the rail.
  for (final chrome in const [true, false])
    testWidgets('caption column 320 ${chrome ? 'chrome' : 'hidden'}', (t) async {
      await _size(t, 320);
      const cue = 'You think you can walk into my house and take what is mine?';
      final l10n = lookupAppLocalizations(const Locale('en'));
      final items = <(IconData, String)>[
        (Icons.favorite_border_rounded, '1.2k'),
        (Icons.chat_bubble_outline_rounded, '86'),
        (Icons.list_rounded, l10n.detailEpisodes),
        (Icons.closed_caption_rounded, l10n.playerSubtitlesRail),
        (Icons.share_rounded, l10n.rewardShare),
        (Icons.settings_rounded, l10n.settings),
        (Icons.skip_next_rounded, l10n.playerNext),
      ];
      await t.pumpWidget(Sizer(
        builder: (_, __, ___) => MaterialApp(
          theme: _theme(),
          home: Scaffold(
            backgroundColor: Colors.black,
            body: Stack(
              children: [
                if (chrome)
                  Positioned(
                    key: const Key('rail'),
                    right: 3.w,
                    bottom: 14.h,
                    child: Column(
                      children: [
                        for (var i = 0; i < items.length; i++) ...[
                          if (i > 0) SizedBox(height: 1.1.h),
                          PlayerRailButton(
                              icon: items[i].$1, label: items[i].$2, onTap: () {}),
                        ],
                      ],
                    ),
                  ),
                Positioned.fill(
                  child: CaptionOverlay(
                    key: const Key('pill'),
                    text: cue,
                    fontSize: 16,
                    rightInset: chrome
                        ? 3.w + PlayerRailButton.minTarget + 16
                        : CaptionOverlay.kCaptionRightInsetChromeHidden,
                  ),
                ),
              ],
            ),
          ),
        ),
      ));
      await t.pump(const Duration(milliseconds: 200));
      final pill = t.renderObject<RenderBox>(find.byKey(const Key('pill')));
      // The pill is the Container inside the padding: find the Text's box.
      final textBox = t.renderObject<RenderBox>(find.text(cue));
      final pillRect = textBox.localToGlobal(Offset.zero) & textBox.size;
      // ignore: avoid_print
      print('CAPTION ${chrome ? 'chrome' : 'hidden'} '
          'textLeft=${pillRect.left.toStringAsFixed(2)} '
          'textRight=${pillRect.right.toStringAsFixed(2)} '
          'textWidth=${pillRect.width.toStringAsFixed(2)} '
          'lines=${(textBox.size.height / 16).round()}');
      if (chrome) {
        final railBox = t.renderObject<RenderBox>(find.byKey(const Key('rail')));
        final railRect = railBox.localToGlobal(Offset.zero) & railBox.size;
        // ignore: avoid_print
        print('CAPTION gap to rail left '
            '${(railRect.left - (pillRect.right + 12)).toStringAsFixed(2)}');
      }
      await _shot(t, 'caption_320_${chrome ? 'chrome' : 'hidden'}');
    });

  // Item 38 and 40: the player's right action rail, and the scrubber it has to
  // clear. Seven buttons, eight when the series has dubs, and both bottom
  // anchors the scrubber uses: 3.h alone, 5.6.h when the sponsor strip is
  // there. Measured, because the audit's numbers were a model of the render.
  for (final w in const [320.0, 412.0])
    for (final eight in const [false, true])
      for (final sponsor in const [false, true])
        testWidgets('player rail ${w.toInt()} ${eight ? 8 : 7}btn '
            '${sponsor ? 'sponsor' : 'plain'}', (t) async {
          t.view.physicalSize = Size(w, w * 2.0);
          t.view.devicePixelRatio = 1.0;
          addTearDown(t.view.resetPhysicalSize);
          addTearDown(t.view.resetDevicePixelRatio);
          final l10n = lookupAppLocalizations(const Locale('en'));
          final items = <(IconData, String)>[
            if (eight) (Icons.translate_rounded, l10n.playerDub),
            (Icons.favorite_border_rounded, '1.2k'),
            (Icons.chat_bubble_outline_rounded, '86'),
            (Icons.list_rounded, l10n.detailEpisodes),
            (Icons.closed_caption_rounded, l10n.playerSubtitlesRail),
            (Icons.share_rounded, l10n.rewardShare),
            (Icons.settings_rounded, l10n.settings),
            (Icons.skip_next_rounded, l10n.playerNext),
          ];
          await t.pumpWidget(Sizer(
            builder: (_, __, ___) => MaterialApp(
              theme: _theme(),
              home: Scaffold(
                backgroundColor: Colors.black,
                body: Stack(
                  children: [
                    Positioned(
                      right: 3.w,
                      bottom: 14.h,
                      child: Column(
                        children: [
                          for (var i = 0; i < items.length; i++) ...[
                            if (i > 0) SizedBox(height: 1.1.h),
                            PlayerRailButton(
                              icon: items[i].$1,
                              label: items[i].$2,
                              onTap: () {},
                            ),
                          ],
                        ],
                      ),
                    ),
                    // The bottom scrubber, in the player's own structure: two
                    // 10 px time labels and the progress bar between them.
                    // VideoProgressIndicator cannot be built without a real
                    // controller, and it contributes only its default 5 dp of
                    // top padding to the row's height (video_player 2.11.1,
                    // padding: EdgeInsets.only(top: 5.0)), so the stand-in is
                    // 5 dp tall and the row is measured as the player builds
                    // it, text-bound.
                    Positioned(
                      key: const Key('scrubber'),
                      left: 4.w,
                      right: 4.w,
                      bottom: sponsor ? 5.6.h : 3.h,
                      child: Row(
                        children: [
                          const Text('01:23',
                              style: TextStyle(
                                  color: Colors.white70, fontSize: 10)),
                          Expanded(
                            child: Padding(
                              padding: EdgeInsets.symmetric(horizontal: 2.w),
                              child: const SizedBox(height: 5),
                            ),
                          ),
                          const Text('12:40',
                              style: TextStyle(
                                  color: Colors.white70, fontSize: 10)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ));
          await t.pump(const Duration(milliseconds: 200));
          final boxes = <Rect>[];
          for (final e in find.byType(PlayerRailButton).evaluate()) {
            final rb = e.renderObject! as RenderBox;
            boxes.add(rb.localToGlobal(Offset.zero) & rb.size);
          }
          final scrubBox =
              t.renderObject<RenderBox>(find.byKey(const Key('scrubber')));
          final scrubTop = scrubBox.localToGlobal(Offset.zero).dy;
          final labels = <String>[];
          for (final e in find
              .descendant(
                  of: find.byType(PlayerRailButton), matching: find.byType(RichText))
              .evaluate()) {
            final rp = e.renderObject as RenderParagraph;
            if (rp.text.toPlainText().trim().isEmpty) continue;
            labels.add('${rp.text.toPlainText()} '
                'w=${rp.size.width.toStringAsFixed(1)} '
                'fs=${rp.text.style?.fontSize}');
          }
          // ignore: avoid_print
          print('RAIL $w ${items.length}btn ${sponsor ? 'sponsor' : 'plain'} '
              'targets=${boxes.map((b) => "${b.width.toStringAsFixed(1)}x${b.height.toStringAsFixed(1)}").join(",")} '
              'top=${boxes.first.top.toStringAsFixed(2)} '
              'bottom=${boxes.last.bottom.toStringAsFixed(2)} '
              'span=${(boxes.last.bottom - boxes.first.top).toStringAsFixed(2)} '
              'gap=${(boxes[1].top - boxes[0].bottom).toStringAsFixed(2)} '
              'rightInset=${(w - boxes.last.right).toStringAsFixed(2)}');
          // ignore: avoid_print
          print('SCRUB $w ${sponsor ? 'sponsor' : 'plain'} '
              'h=${scrubBox.size.height.toStringAsFixed(2)} '
              'top=${scrubTop.toStringAsFixed(2)} '
              'railBottomToScrubTop='
              '${(scrubTop - boxes.last.bottom).toStringAsFixed(2)}');
          // ignore: avoid_print
          print('LABELS $w ${labels.join(" | ")}');
          if (!sponsor) await _shot(t, 'player_rail_${w.toInt()}_${items.length}');
        });

  for (final w in const [320.0, 412.0, 800.0]) {
    final px = w.toInt();

    testWidgets('tab bar $px', (t) async {
      await _size(t, w);
      await t.pumpWidget(ChangeNotifierProvider<LocaleProvider>(
        create: (_) => LocaleProvider(),
        child: _screen(const Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: MainTabBar(currentIndex: 0, onTap: _ignore, isDark: true),
          ),
        )),
      ));
      for (final e in find.descendant(of: find.byType(MainTabBar), matching: find.byType(RichText)).evaluate()) {
        final rp = e.renderObject as RenderParagraph;
        final st = rp.text.style;
        // ignore: avoid_print
        print('TABLABEL ${rp.text.toPlainText()} fs=${st?.fontSize} h=${rp.size.height.toStringAsFixed(1)} w=${rp.size.width.toStringAsFixed(1)}');
        // Audit 3: a label (not an icon glyph, which is 22) is never under 10.
        if (st?.fontSize != 22.0) {
          expect(st!.fontSize!, greaterThanOrEqualTo(10.0));
          expect(rp.didExceedMaxLines, isFalse);
        }
      }
      await _shot(t, 'tabbar_$px');
    });
  }

  // TODO(item 2): this frame does not prove what it looks like it proves.
  // The chips still read "Romance / Revenge / Kids" because ZT.code is only
  // set by the app's MaterialApp builder, which this test does not use, and
  // the "All" chip paints 全部 as two bars, so the CJK fallback is not reaching
  // that label either. Make the test build the app theme with ZT.code = 'zh'
  // and a zh locale before it is used as evidence for the genre wiring.
  testWidgets('chips zh 320', (t) async {
    await _size(t, 320);
    await t.pumpWidget(ProviderScope(
      overrides: [dramaGenresProvider.overrideWith((ref) async => _genres)],
      child: Sizer(
        builder: (_, __, ___) => MaterialApp(
          theme: _theme(),
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          // The app sets ZT.code from the locale in its own MaterialApp
          // builder; without the same call here zt() answers in English and a
          // "zh" frame is not a zh frame.
          builder: (context, child) {
            ZT.sync(context);
            return child!;
          },
          home: const Scaffold(
            body: Align(
                alignment: Alignment.topCenter, child: GenreFilterChips()),
          ),
        ),
      ),
    ));
    await _shot(t, 'chips_zh_320');
  });
  // Item 2, the Missions banner sentence. In 1.1.10 this frame read "Next: 1
  // episode in the peak hour today · +8 coins" inside an otherwise Chinese
  // screen, because the headline was assembled in English in the widget. It
  // now comes from the ARB, so the same frame is Chinese end to end.
  for (final mw in const [320.0, 412.0]) {
  testWidgets('missions zh ${mw.toInt()}', (t) async {
    await _size(t, mw);
    await t.pumpWidget(ProviderScope(
      child: Sizer(
        builder: (_, __, ___) => MaterialApp(
          theme: _theme(),
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) {
            ZT.sync(context);
            return child!;
          },
          home: const MissionsScreen(),
        ),
      ),
    ));
    await _shot(t, 'missions_zh_${mw.toInt()}');
  });
  }

  testWidgets('cjk diagnostic', (t) async {
    await _size(t, 320);
    await t.pumpWidget(Sizer(
      builder: (_, __, ___) => MaterialApp(
        theme: _theme(),
        home: const Scaffold(
          body: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('全部 plain',
                  style: TextStyle(fontSize: 28, color: Colors.white)),
              Text('全部 fallback',
                  style: TextStyle(
                      fontSize: 28,
                      color: Colors.white,
                      fontFamilyFallback: ['Noto Sans SC'])),
              Text('全部 family',
                  style: TextStyle(
                      fontSize: 28,
                      color: Colors.white,
                      fontFamily: 'Noto Sans SC')),
            ]),
          ),
        ),
      ),
    ));
    await _shot(t, 'cjk_diag');
  });

  // A game board is a fixed-aspect surface with captions around it: the place
  // a 200% system font is most likely to overflow. Snake and match3 are the
  // two that carry prose (the start card's legend and the match3 instruction
  // line), so they are the two that get measured at 200%.
  testWidgets('poster title never shows less at a wider width', (t) async {
    final shown = <int, int>{};
    for (final w in const [320.0, 412.0, 800.0]) {
      await _size(t, w);
      await t.pumpWidget(ProviderScope(
        child: Sizer(
          builder: (_, __, ___) => MaterialApp(
            theme: _theme(),
            home: const Scaffold(
              body: Center(
                child: SizedBox(
                  width: 150,
                  height: 230,
                  child: SeriesPosterCard(
                      series: SeriesModel(
                          id: 'p1',
                          slug: 'p1',
                          title:
                              "The CEO's Revenge Is a Very Long Series Title Indeed",
                          coverImageUrl: 'asset:assets/posters/p0012.jpg')),
                ),
              ),
            ),
          ),
        ),
      ));
      final txt = t.widget<Text>(find.byKey(posterTitleKey)).data!;
      shown[w.toInt()] = txt.length;
      // ignore: avoid_print
      print('TITLECHARS ${w.toInt()} $shown "$txt"');
    }
    expect(shown[412]! >= shown[320]! &&
            shown[800]! >= shown[412]!,
        isTrue,
        reason: 'a wider card must not show less title: $shown');
  });

  testWidgets('poster title: tight ellipsis, full title in Semantics',
      (t) async {
    const long = "The CEO's Revenge Is a Very Long Series Title Indeed";
    await _size(t, 320);
    await t.pumpWidget(ProviderScope(
      child: Sizer(
        builder: (_, __, ___) => MaterialApp(
          theme: _theme(),
          home: const Scaffold(
            body: Center(
              child: SizedBox(
                width: 96,
                child: SeriesPosterCard(
                    series: SeriesModel(
                        id: 'p1',
                        slug: 'p1',
                        title:
                            "The CEO's Revenge Is a Very Long Series Title Indeed",
                        coverImageUrl: 'asset:assets/posters/p0012.jpg')),
              ),
            ),
          ),
        ),
      ),
    ));
    final txt = t.widget<Text>(find.byKey(posterTitleKey)).data!;
    // ignore: avoid_print
    print('ELLIPSIS "$txt"');
    expect(txt.endsWith('\u2026'), isTrue, reason: 'a long title truncates');
    expect(txt.contains(' \u2026'), isFalse,
        reason: 'the ellipsis must sit tight against the last word: "$txt"');
    final sem = t.widget<Semantics>(find
        .ancestor(of: find.byKey(posterTitleKey), matching: find.byType(Semantics))
        .first);
    expect(sem.properties.label, long,
        reason: 'a screen reader still gets the whole title');
  });

  // Does the card grow when the title takes a third line, or does the meta get
  // pushed out? Measured at the real cell width in a fixed 300 dp box.
  testWidgets('poster card grows a line at 200%', (t) async {
    for (final scale in const [1.0, 2.0]) {
      await _size(t, 320);
      await t.pumpWidget(ProviderScope(
        child: Sizer(
          builder: (_, __, ___) => MaterialApp(
            theme: _theme(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: Scaffold(
              backgroundColor: const Color(0xFF000000),
              body: Center(
                child: SizedBox(
                  width: 96,
                  height: 300,
                  child: const SeriesPosterCard(
                      series: SeriesModel(
                          id: 'p1',
                          slug: 'p1',
                          title:
                              "The CEO's Revenge Is a Very Long Series Title Indeed",
                          coverImageUrl: 'asset:assets/posters/p0012.jpg')),
                ),
              ),
            ),
          ),
        ),
      ));
      final title = t.getRect(find.byKey(posterTitleKey));
      final meta = t.getRect(find.text('Completed'));
      final poster = t.getRect(find.byType(ClipRRect).first);
      final txt = t.widget<Text>(find.byKey(posterTitleKey)).data!;
      // ignore: avoid_print
      print('GROW ${scale}x title=${title.height.toStringAsFixed(1)} '
          'meta=${meta.top.toStringAsFixed(1)}..${meta.bottom.toStringAsFixed(1)} '
          'poster=${poster.width.toStringAsFixed(1)}x${poster.height.toStringAsFixed(1)} '
          'chars=${txt.length}');
    }
  });

  testWidgets('poster meta word is never cut', (t) async {
    for (final scale in const [1.0, 2.0]) {
      for (final w in const [320.0, 412.0, 800.0]) {
        await _size(t, w);
        await t.pumpWidget(ProviderScope(
          child: Sizer(
            builder: (_, __, ___) => MaterialApp(
              theme: _theme(),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: 30.0.w,
                    child: const SeriesPosterCard(
                        series: SeriesModel(
                            id: 'p1',
                            slug: 'p1',
                            title: 'Title',
                            coverImageUrl: 'asset:assets/posters/p0012.jpg')),
                  ),
                ),
              ),
            ),
          ),
        ));
        final el = find.byKey(posterMetaKey).evaluate().first;
        final para = el.renderObject! as RenderParagraph;
        final word = (el.widget as Text).data!;
        // A word that does not fit would show an ellipsis or break; one that
        // fits lays out as a single line with no overflow.
        expect(para.didExceedMaxLines, isFalse,
            reason: '"$word" cut at ${w}dp ${scale}x');
        expect(para.size.height < para.size.width * 2, isTrue);
        final lines = para.getBoxesForSelection(
            TextSelection(baseOffset: 0, extentOffset: word.length));
        expect(lines.length, 1,
            reason: '"$word" broke across lines at ${w}dp ${scale}x');
        // ignore: avoid_print
        print('META ${scale}x ${w.toInt()} "$word" box=${para.size.width.toStringAsFixed(1)}');
      }
    }
  });

  // NOTE on the 1.75 threshold in series_poster_card.dart: at text scale >= 1.75
  // the title may take 3 lines and the meta 4. 1.75 is below the 2.0 the OS
  // offers as its large setting and above the 1.3-1.5 many phones default to,
  // so ordinary large text keeps the compact card and only a deliberate
  // "very large" setting grows it. The real-label test below fails at 2.0 if
  // the meta is held to two lines ("CEO / Billionaire - 120 EP" is cut), so
  // do not remove the threshold without re-running it.
  testWidgets('poster long genre label at 200% in the 320 cell', (t) async {
    await _size(t, 320);
    await t.pumpWidget(ProviderScope(
      child: Sizer(
        builder: (_, __, ___) => MaterialApp(
          theme: _theme(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2.0)),
            child: child!,
          ),
          home: Scaffold(
            backgroundColor: const Color(0xFF000000),
            body: Center(
              child: SizedBox(
                width: 30.0.w,
                child: const SeriesPosterCard(
                    series: SeriesModel(
                        id: 'p1',
                        slug: 'p1',
                        title:
                            "The CEO's Revenge Is a Very Long Series Title Indeed",
                        genreName: 'CEO / Billionaire',
                        totalEpisodes: 120,
                        coverImageUrl: 'asset:assets/posters/p0012.jpg')),
              ),
            ),
          ),
        ),
      ),
    ));
    await _shot(t, 'poster_long_meta200_320');
  });

  // The app's real status vocabulary, taken from the sources rather than typed:
  // the model's own labels ("Completed" / "Ongoing") and every metaLine the
  // genre table can produce (genreZh holds all eight catalogue genres).
  testWidgets('poster meta: no word of any real label is cut', (t) async {
    final labels = <SeriesModel>[
      const SeriesModel(id: 'a', slug: 'a', title: 'T', isCompleted: true),
      const SeriesModel(id: 'b', slug: 'b', title: 'T', isCompleted: false),
      for (final g in genreZh.keys)
        SeriesModel(
            id: g, slug: g, title: 'T', genreName: g, totalEpisodes: 120),
    ];
    final failures = <String>[];
    for (final scale in const [1.0, 2.0]) {
      for (final w in const [320.0, 412.0, 800.0]) {
        for (final series in labels) {
          await _size(t, w);
          await t.pumpWidget(ProviderScope(
            child: Sizer(
              builder: (_, __, ___) => MaterialApp(
                theme: _theme(),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: TextScaler.linear(scale)),
                  child: child!,
                ),
                home: Scaffold(
                  body: Center(
                    child: SizedBox(
                        width: 30.0.w, child: SeriesPosterCard(series: series)),
                  ),
                ),
              ),
            ),
          ));
          final el = find.byKey(posterMetaKey).evaluate().first;
          final para = el.renderObject! as RenderParagraph;
          final text = (el.widget as Text).data!;
          if (para.didExceedMaxLines) failures.add('"$text" cut @${w}dp ${scale}x');
          // No painted line opens or closes on a separator. Lines are read
          // from where each character actually lands, not from the string.
          final byTop = <int, StringBuffer>{};
          for (var k = 0; k < text.length; k++) {
            if (text[k] == '\n') continue;
            final bx = para.getBoxesForSelection(
                TextSelection(baseOffset: k, extentOffset: k + 1));
            if (bx.isEmpty) continue;
            (byTop[bx.first.top.round()] ??= StringBuffer()).write(text[k]);
          }
          for (final raw in byTop.values) {
            final line = raw.toString().trim();
            if (line.startsWith('/') ||
                line.startsWith('\u00B7') ||
                line.endsWith('/') ||
                line.endsWith('\u00B7')) {
              failures.add('separator on the edge of "$line" in "$text" @${w}dp ${scale}x');
            }
          }
          for (final m in RegExp(r'\S+').allMatches(text)) {
            final boxes = para.getBoxesForSelection(TextSelection(
                baseOffset: m.start, extentOffset: m.end));
            // A word split across lines yields boxes at different tops.
            if (boxes.map((b) => b.top.round()).toSet().length > 1) {
              failures.add('"${m.group(0)}" of "$text" broken @${w}dp ${scale}x');
            }
          }
        }
      }
    }
    expect(failures, isEmpty, reason: failures.take(6).join('; '));
  });

  // The same invariant in the width the title actually gets in the app: the
  // grid hands the card a 30%-of-screen cell, so the cell (and the title box)
  // widens with the device. The fixed 150 box above does not.
  testWidgets('poster title in a real grid cell', (t) async {
    final shown = <int, int>{};
    final boxes = <int, String>{};
    for (final w in const [320.0, 412.0, 800.0]) {
      await _size(t, w);
      await t.pumpWidget(ProviderScope(
        child: Sizer(
          builder: (_, __, ___) => MaterialApp(
            theme: _theme(),
            home: Scaffold(
              backgroundColor: const Color(0xFF000000),
              body: Center(
                child: SizedBox(
                  width: 30.0.w,
                  child: const SeriesPosterCard(
                      series: SeriesModel(
                          id: 'p1',
                          slug: 'p1',
                          title:
                              "The CEO's Revenge Is a Very Long Series Title Indeed",
                          coverImageUrl: 'asset:assets/posters/p0012.jpg')),
                ),
              ),
            ),
          ),
        ),
      ));
      final txt = t.widget<Text>(find.byKey(posterTitleKey)).data!;
      shown[w.toInt()] = txt.length;
      final r = t.getRect(find.byKey(posterTitleKey));
      boxes[w.toInt()] = '${r.width.toStringAsFixed(1)}x${r.height.toStringAsFixed(1)}'
          '@${r.left.toStringAsFixed(1)},${r.top.toStringAsFixed(1)}';
      // ignore: avoid_print
      print('CELLCHARS ${w.toInt()} $shown box=$boxes "$txt"');
    }
    expect(shown[412]! >= shown[320]! && shown[800]! >= shown[412]!, isTrue,
        reason: 'a wider cell must not show less title: $shown');
  });

  for (final w in _widths) {
    final px = w.toInt();
    testWidgets('poster cell $px', (t) async {
      await _size(t, w);
      await t.pumpWidget(ProviderScope(
        child: Sizer(
          builder: (_, __, ___) => MaterialApp(
            theme: _theme(),
            home: Scaffold(
              backgroundColor: const Color(0xFF000000),
              body: Center(
                child: SizedBox(
                  width: 30.0.w,
                  child: const SeriesPosterCard(
                      series: SeriesModel(
                          id: 'p1',
                          slug: 'p1',
                          title:
                              "The CEO's Revenge Is a Very Long Series Title Indeed",
                          coverImageUrl: 'asset:assets/posters/p0012.jpg')),
                ),
              ),
            ),
          ),
        ),
      ));
      await _shot(t, 'poster_cell_$px');
    });

    testWidgets('poster cell $px at 200%', (t) async {
      await _size(t, w);
      await t.pumpWidget(ProviderScope(
        child: Sizer(
          builder: (_, __, ___) => MaterialApp(
            theme: _theme(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2.0)),
              child: child!,
            ),
            home: Scaffold(
              backgroundColor: const Color(0xFF000000),
              body: Center(
                child: SizedBox(
                  width: 30.0.w,
                  child: const SeriesPosterCard(
                      series: SeriesModel(
                          id: 'p1',
                          slug: 'p1',
                          title:
                              "The CEO's Revenge Is a Very Long Series Title Indeed",
                          coverImageUrl: 'asset:assets/posters/p0012.jpg')),
                ),
              ),
            ),
          ),
        ),
      ));
      await _shot(t, 'poster_cell200_$px');
    });
  }

  for (final w in const [320.0, 800.0]) {
    final px = w.toInt();
    for (final scale in const [1.0, 2.0]) {
      testWidgets('snake bounds $px @${scale}x', (t) async {
        SnakeScreen.animate = false;
        await _size(t, w);
        await t.pumpWidget(
            scale == 1.0 ? _screen(const SnakeScreen(seed: 7)) : _scaled(const SnakeScreen(seed: 7)));
        await t.pump(const Duration(milliseconds: 400));
        final bad = outOfBoundsText(t);
        expect(bad, isEmpty, reason: 'text outside the screen:\n${bad.join('\n')}');
      });
      testWidgets('match3 bounds $px @${scale}x', (t) async {
        await _size(t, w);
        await t.pumpWidget(
            scale == 1.0 ? _screen(const Match3Screen(seed: 7)) : _scaled(const Match3Screen(seed: 7)));
        await t.pump(const Duration(milliseconds: 400));
        final bad = outOfBoundsText(t);
        expect(bad, isEmpty, reason: 'text outside the screen:\n${bad.join('\n')}');
      });
    }
  }

  for (final w in const [320.0, 800.0]) {
    final px = w.toInt();
    testWidgets('snake 200% $px', (t) async {
      SnakeScreen.animate = false;
      await _size(t, w);
      await t.pumpWidget(_scaled(const SnakeScreen(seed: 7)));
      for (final e in find.byType(Text).evaluate()) {
        final tw = e.widget as Text;
        final r = t.getRect(find.byElementPredicate((x) => x == e));
        // ignore: avoid_print
        print('GTEXT "${tw.data}" ${r.left.toStringAsFixed(0)},'
            '${r.top.toStringAsFixed(0)} ${r.width.toStringAsFixed(0)}x'
            '${r.height.toStringAsFixed(0)} size=${tw.style?.fontSize}');
      }
      for (final e in find
          .byElementPredicate((x) => x.widget.runtimeType.toString() == '_Joystick')
          .evaluate()) {
        final r = t.getRect(find.byElementPredicate((x) => x == e));
        // ignore: avoid_print
        print('GJOY ${r.left.toStringAsFixed(0)},${r.top.toStringAsFixed(0)} '
            '${r.width.toStringAsFixed(0)}x${r.height.toStringAsFixed(0)}');
      }
      await _shot(t, 'snake200_$px');
    });
    testWidgets('match3 200% $px', (t) async {
      await _size(t, w);
      await t.pumpWidget(_scaled(const Match3Screen(seed: 7)));
      for (final e in find.byType(Text).evaluate()) {
        final tw = e.widget as Text;
        final r = t.getRect(find.byElementPredicate((x) => x == e));
        // ignore: avoid_print
        print('GTEXT "${tw.data}" ${r.left.toStringAsFixed(0)},'
            '${r.top.toStringAsFixed(0)} ${r.width.toStringAsFixed(0)}x'
            '${r.height.toStringAsFixed(0)} size=${tw.style?.fontSize}');
      }
      for (final e in find
          .byElementPredicate((x) => x.widget.runtimeType.toString() == '_Joystick')
          .evaluate()) {
        final r = t.getRect(find.byElementPredicate((x) => x == e));
        // ignore: avoid_print
        print('GJOY ${r.left.toStringAsFixed(0)},${r.top.toStringAsFixed(0)} '
            '${r.width.toStringAsFixed(0)}x${r.height.toStringAsFixed(0)}');
      }
      await _shot(t, 'match3_200_$px');
    });
  }

  for (final w in const [320.0, 412.0, 800.0]) {
    final px = w.toInt();
    testWidgets('poster 200% $px', (t) async {
      await _size(t, w);
      await t.pumpWidget(ProviderScope(
        child: Sizer(
          builder: (_, __, ___) => MaterialApp(
            theme: _theme(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2.0)),
              child: child!,
            ),
            home: const Scaffold(
              body: Center(
                child: SizedBox(
                  width: 150,
                  height: 230,
                  child: SeriesPosterCard(
                      series: SeriesModel(
                          id: 'p1',
                          slug: 'p1',
                          title:
                              'The CEO\'s Revenge Is a Very Long Series Title Indeed',
                          coverImageUrl: 'asset:assets/posters/p0012.jpg')),
                ),
              ),
            ),
          ),
        ),
      ));
      for (final e in find.byType(Text).evaluate()) {
        final tw = e.widget as Text;
        final dflt = DefaultTextStyle.of(e).style;
        final merged = dflt.merge(tw.style);
        final r = t.getRect(find.byElementPredicate((x) => x == e));
        // ignore: avoid_print
        print('HARNESS$px "${tw.data}" '
            'own=${tw.style?.fontFamily}/${tw.style?.fontSize}/${tw.style?.fontWeight} '
            'default=${dflt.fontFamily}/${dflt.fontSize} '
            'merged=${merged.fontFamily}/${merged.fontSize} '
            'rect=${r.left.toStringAsFixed(0)},${r.top.toStringAsFixed(0)} '
            '${r.width.toStringAsFixed(0)}x${r.height.toStringAsFixed(0)}');
      }
      await _shot(t, 'poster200_$px');
    });
  }
}

void _ignore(int _) {}

class _FakeAuth implements AuthActions {
  @override
  Future<void> signInEmail(String email, String password) async {}
  @override
  Future<void> registerEmail(
      {required String name,
      required String email,
      required String password}) async {}
  @override
  Future<bool> signInGoogle() async => true;
  @override
  Future<bool> signInApple() async => true;
  @override
  Future<bool> signInGuest() async => true;
  @override
  Future<bool> sendPasswordReset(String email) async => true;
}
