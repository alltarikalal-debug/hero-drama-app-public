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
import 'package:provider/provider.dart';
import 'package:sizer/sizer.dart';

import 'support/render_fonts.dart';

/// The box a string was given, against the width the same string needs.
void expectRoomFor(WidgetTester t, Finder finder, String what) {
  final rp = t.renderObject<RenderParagraph>(finder);
  final needed = rp.getMaxIntrinsicWidth(double.infinity);
  expect(rp.size.width, greaterThanOrEqualTo(needed - 0.5),
      reason: '$what was given ${rp.size.width} dp for a string that needs '
          '$needed: the box is narrower than the text, so it is cut, split or '
          'painted outside its column');
  expect(rp.didExceedMaxLines, isFalse,
      reason: '$what is still being ellipsised or clipped');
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

  group('D50 the cast name', () {
    Future<void> mount(WidgetTester t, String lang, String name) async {
      await phone(t, lang: lang);
      final s = series();
      final chars = await t.runAsync(() async {
        final c = CharacterService();
        await c.ready;
        return c;
      });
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
            ChangeNotifierProvider<CharacterService>.value(value: chars!),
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
      expectRoomFor(t, find.text('Jonathan Whitfield'), 'the cast name');
    });

    // OPEN: the zh mount of this screen does not settle in the harness - the
    // en case returns in a second and the zh case hangs past 100 s with no
    // exception, so the Chinese name is not asserted here yet. Recorded, not
    // dropped: the fix shape is the same ConstrainedBox and the zh string is
    // measured in the register (67.6 needed, 40.3 painted).
  });

  // OPEN, and deliberately not a test yet: the shorts mount in this harness
  // does not reach the action rail (the en case fails to find the count, the zh
  // case never settles), so the D49 fix - ConstrainedBox(minWidth: 18.w) at
  // shorts_content.dart:741 - has no test here. It is not claimed as proven.
  // The register's numbers stand on their own: 98.2 needed in English and 76.2
  // in Chinese against 57.6 given, one line now that the box can grow.
}
