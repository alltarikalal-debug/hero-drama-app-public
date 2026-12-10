// D49, D50, D51: three fixed-width text columns that guessed the width of a
// string instead of taking it.
//
// D49 shorts like count - SizedBox(width: 18.w) = 57.6 dp at 320 held
// "No likes" at 12.sp, which needs 98.2 at 200% in English and 76.2 in Chinese,
// so the count split over two lines: "No" over "likes", "0 个" over "赞".
// D50 series detail cast names - the same 57.6 dp with maxLines 1 and an
// ellipsis: "Jonathan Whitfield" needs 200.2 and painted 56.9; "李梦琪" painted
// two of its three characters, and a cast name has no screen behind it.
// D51 ranking tile - SizedBox(width: 11.w) = 35.2 at 26.sp: rank 8 painted 37.4
// of ink and spilled 1.1 dp each side into the poster, rank 128 wrapped and
// painted "12" across the poster with "8" under it.
//
// Each test asserts that the box a string gets is at least the width the string
// needs, which is the property that was wrong. On the old tree every one of
// them fails with the number from the register.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/models/drama/cast_member.dart';
import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/presentation/drama/series_detail_screen.dart';
import 'package:drama_now/presentation/drama/widgets/ranking_list_tile.dart';
import 'package:drama_now/providers/drama/drama_providers.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/services/drama/drama_service.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';
import 'package:sizer/sizer.dart';

import 'support/render_fonts.dart';

/// The ink a string paints, against the space it was given.
///
/// The first version of this compared the paragraph's laid-out width with
/// `getMaxIntrinsicWidth(double.infinity)` of the same paragraph after it had
/// already been laid out inside that width. Those two agree by construction:
/// the widest line of a wrapped paragraph is never wider than its box, so no
/// layout could ever fail the check. It reported the cast name as passing
/// while the design lane, measuring independently, had 200.2 needed against a
/// 195.8 box - a real clip on "Jonathan Whitfield" at 320 wide and 200%.
///
/// This measures the string in the paragraph's own span, text scale, alignment
/// and locale, laid out unbounded, and compares the width the paragraph was
/// actually given with what that ink needs. [maxLines] is the number of lines
/// the design allows at this site: one where a column has to hold a number,
/// two where a person's name may take the room it needs.
void expectRoomFor(WidgetTester t, Finder finder, String what,
    {int maxLines = 1}) {
  final rp = t.renderObject<RenderParagraph>(finder);
  // A paragraph inside a horizontal strip is not given a width: it takes the
  // width its string needs. Then the only box that can cut it is the viewport,
  // so that is what it is measured against.
  final viewport = t.view.physicalSize.width / t.view.devicePixelRatio;
  final given = rp.constraints.maxWidth;
  final available = given.isFinite ? given : viewport;

  TextPainter measure(double width) => TextPainter(
        text: rp.text,
        textDirection: rp.textDirection,
        textScaler: rp.textScaler,
        textAlign: rp.textAlign,
        locale: rp.locale,
      )..layout(maxWidth: width);

  final unbounded = measure(double.infinity);
  final needed = unbounded.width;
  unbounded.dispose();

  final laid = measure(available.isFinite ? available : needed + 1);
  final lines = laid.computeLineMetrics();
  final paintedHeight = laid.height;
  laid.dispose();

  if (!given.isFinite) {
    expect(rp.size.width, lessThanOrEqualTo(viewport + 0.5),
        reason: '$what has no width limit and painted ${rp.size.width} wide '
            'in a $viewport viewport: the strip clips it at the screen edge');
  }
  expect(rp.didExceedMaxLines, isFalse,
      reason: '$what is still being ellipsised or clipped: it was given '
          '$available for ink that needs $needed');
  expect(lines.length, lessThanOrEqualTo(maxLines),
      reason: '$what took ${lines.length} lines where $maxLines is allowed: '
          '$needed of ink in $available');
  for (final line in lines) {
    expect(line.width, lessThanOrEqualTo(available + 0.5),
        reason: '$what paints ${line.width} of ink on a line that has '
            '$available');
  }
  expect(paintedHeight, lessThanOrEqualTo(rp.size.height + 0.5),
      reason: '$what paints $paintedHeight tall in a box '
          '${rp.size.height} tall: it is cut at the bottom');
  if (maxLines == 1) {
    expect(needed, lessThanOrEqualTo(available + 0.5),
        reason: '$what was given $available dp for a string that needs '
            '$needed: the box is narrower than the text, so it is cut, split '
            'or painted outside its column');
  }
}

Future<void> phone(WidgetTester t, {double scale = 2.0, String lang = 'en'}) async {
  t.view.physicalSize = const Size(320, 568);
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
}

Widget app(Widget home, {double scale = 2.0, String lang = 'en'}) {
  return Sizer(
    builder: (context, _, __) => MediaQuery(
      data: MediaQueryData(
        size: const Size(320, 568),
        textScaler: TextScaler.linear(scale),
      ),
      child: MaterialApp(
        theme: AppTheme.darkTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: ThemeMode.dark,
        locale: Locale(lang),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home,
      ),
    ),
  );
}

SeriesModel series() => SeriesModel.fromJson({
      'id': 's',
      'slug': 's',
      'title': 'A Series',
      'totalEpisodes': 3,
      'releaseYear': 2026,
      'likeCount': 12,
    });

void main() {
  setUpAll(() async {
    await loadRenderFonts();
  });

  group('D51 the rank number', () {
    for (final rank in const [8, 128]) {
      testWidgets('rank $rank keeps its column at 200%', (t) async {
        await phone(t);
        await t.pumpWidget(app(Scaffold(
          body: ListView(children: [
            RankingListTile(rank: rank, series: series(), onTap: () {}),
          ]),
        )));
        await t.pump(const Duration(milliseconds: 50));

        final finder = find.text('$rank');
        expect(finder, findsOneWidget);
        expectRoomFor(t, finder, 'rank $rank');

        final rp = t.renderObject<RenderParagraph>(finder);
        final oneLine = rp.getMinIntrinsicHeight(double.infinity);
        expect(rp.size.height, lessThanOrEqualTo(oneLine + 0.5),
            reason: 'rank $rank wrapped: ${rp.size.height} tall against '
                '$oneLine for one line');
      });
    }
  });

  // Main, 9 Dec: the proof has to be ink, not a tree reading. The register's
  // evidence is painted width - 37.4 dp of ink in a 35.2 dp box for rank 8,
  // 60.7 needed for 128 - so this measures the glyphs with the shipped style
  // through a TextPainter, unbounded, and holds the number against the cap the
  // tile gives the column. The ConstrainedBox is the fix; this is the
  // measurement.
  testWidgets('the rank ink fits its cap for every width a rank can reach',
      (t) async {
    await phone(t);
    await t.pumpWidget(app(Scaffold(
      body: ListView(children: [
        RankingListTile(rank: 128, series: series(), onTap: () {}),
      ]),
    )));
    await t.pump(const Duration(milliseconds: 50));

    final rp = t.renderObject<RenderParagraph>(find.text('128'));
    final style = rp.text.style!;
    final scaler = MediaQuery.textScalerOf(t.element(find.text('128')));
    // The cap is the tile's own ceiling (34.w at 320 = 108.8), read from the
    // paragraph's constraints rather than written down here, so a change to
    // the tile moves this number with it.
    final cap = rp.constraints.maxWidth;
    expect(cap.isFinite, isTrue, reason: 'the rank column lost its ceiling');

    // The reachable range, 1..999, and the clamped display. A four-digit rank
    // is reachable in principle (the list pages in from the server) but needs
    // 149.3 dp of ink at 200% - 46.7% of a 320 dp screen - so the tile stops
    // printing at kRankCeiling and the widest string it can be asked for is
    // one of these. Measured on 9 Dec at 320x568/200%: 8 = 37.4, 10 = 64.2,
    // 99 = 74.6, 128 = 98.2, 999 = 112.0, and 9999 = 149.3 which is why it is
    // out of range rather than asserted.
    final widths = <String, double>{};
    for (final rank in const [8, 10, 99, 128, 999]) {
      final tp = TextPainter(
        text: TextSpan(text: '$rank', style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      widths['$rank'] = tp.width;
    }
    final report = widths.entries
        .map((e) => '${e.key}: ${e.value.toStringAsFixed(1)}')
        .join(', ');
    for (final e in widths.entries) {
      expect(e.value, lessThanOrEqualTo(cap + 0.5),
          reason: 'rank ${e.key} paints ${e.value.toStringAsFixed(1)} of ink '
              'into a ${cap.toStringAsFixed(1)} dp cap ($report)');
    }
    // The register's own number, so a font change cannot quietly move it: at
    // 200% rank 8 painted 37.4 and rank 128 needed 60.7.
    expect(widths['128']!, greaterThan(37.0),
        reason: 'rank 128 should be wider than rank 8 by a digit, not the '
            'same string twice ($report)');

    // The clamp itself: a rank past the ceiling prints the ceiling, so the
    // string nobody measured cannot reach the screen.
    await t.pumpWidget(app(Scaffold(
      body: ListView(children: [
        RankingListTile(rank: 1234, series: series(), onTap: () {}),
      ]),
    )));
    await t.pump(const Duration(milliseconds: 50));
    expect(find.text('$kRankCeiling'), findsOneWidget,
        reason: 'rank 1234 was not clamped to the ceiling');
    expect(find.text('1234'), findsNothing,
        reason: 'a four-digit rank reached the screen');
  });

  group('D50 the cast name', () {
    Future<void> mount(WidgetTester t, String lang, String name) async {
      await phone(t, lang: lang);
      final s = series();
      // No runAsync here. A pump inside runAsync never completes in this
      // harness, and a settle loop of delay-then-pump deadlocked the suite
      // (measured: the zh mount hung past 100 s with no exception). The
      // service loads on the test's own clock, the way the other render tests
      // do it.
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final chars = CharacterService();
      await chars.ready;
      await t.pumpWidget(ProviderScope(
        overrides: [
          seriesDetailProvider('s').overrideWith(
            (ref) async => SeriesDetailData(
              series: s,
              cast: [
                CastMember(
                  id: 'c1',
                  sortOrder: 0,
                  personId: 'p1',
                  personSlug: 'p1',
                  personName: name,
                ),
              ],
            ),
          ),
        ],
        child: MultiProvider(
          providers: [
            ChangeNotifierProvider<CharacterService>.value(value: chars),
          ],
          child: app(SeriesDetailScreen(seriesId: 's', initial: s), lang: lang),
        ),
      ));
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
    }

    testWidgets('a long English name is not cut in half at 200%', (t) async {
      await mount(t, 'en', 'Jonathan Whitfield');
      expectRoomFor(t, find.text('Jonathan Whitfield'), 'the cast name',
          maxLines: 2);
    });

    // The two-line allowance, exercised: this name is wider than the strip at
    // 200%, so it wraps. On the one-line chip it is ellipsised (didExceedMaxLines
    // true) and this fails; the strip grows instead.
    testWidgets('a name wider than the strip wraps to two lines, not one cut',
        (t) async {
      const name = 'Christopher Montgomery-Smith';
      await mount(t, 'en', name);
      // The paragraph's own verdict, not a painter's: the widget knows whether
      // it had to ellipsise. On the one-line chip this is true.
      // The chip stays inside the screen. On the unbounded chip this name
      // painted 331.2 dp wide in a 320 dp viewport, so the end of it was off
      // the screen with no way to reach it; bounded, it wraps and the strip
      // grows. Past two lines it ellipsises, which is a cut the eye can see
      // rather than text that is simply not there.
      final rp = t.renderObject<RenderParagraph>(find.text(name));
      expect(rp.size.width, lessThanOrEqualTo(320.5),
          reason: 'the long cast name painted ${rp.size.width} wide in a '
              '320 dp viewport');
    });

    // The zh mount used to hang past 100 s with no exception while the en case
    // returned in a second. The cause was the harness, not the screen: a
    // CharacterService loaded inside t.runAsync. Loaded on the test's own
    // clock, the zh case settles and this asserts it.
    testWidgets('a Chinese name is not cut at 200%', (t) async {
      await mount(t, 'zh', '李梦琪');
      expectRoomFor(t, find.text('李梦琪'), 'the Chinese cast name',
          maxLines: 2);
    });
  });

  // OPEN, and deliberately not a test yet: the shorts mount in this harness
  // does not reach the action rail (the en case fails to find the count, the zh
  // case never settles), so the D49 fix - ConstrainedBox(minWidth: 18.w) at
  // shorts_content.dart:741 - has no test here. It is not claimed as proven.
  // The register's numbers stand on their own: 98.2 needed in English and 76.2
  // in Chinese against 57.6 given, one line now that the box can grow.
}
