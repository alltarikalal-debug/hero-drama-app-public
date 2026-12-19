// A star rating needs people behind it.
//
// The meta row printed "★ 4.5" whenever ratingAvg was above zero, without ever
// looking at ratingCount. An average with no ratings behind it is not a number
// anyone gave: it reads as social proof that does not exist. The row now needs
// both fields, and this file pins the pair in both directions - no star at
// count 0, star at count 3 - so the zero below is a zero the detector has
// proven it can see.
//
// Measured against the live API on 2026-12-18: all 113 series come back with
// ratingCount 0 and ratingAvg 0, so today the star is hidden everywhere by the
// first branch. The second case is the one that keeps this test honest.
// Tagged serial: in the build job's pool the second case hit the file's ten
// minute timeout inside the service load while the same file passed in the
// verify shards. It runs on its own, one file at a time, in the build job.
@Tags(['serial'])
library;

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/presentation/drama/series_detail_screen.dart';
import 'package:drama_now/providers/drama/drama_providers.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/services/drama/drama_service.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'support/render_fonts.dart';

void main() {
  // The service on the test's own clock, which is the harness's own rule 3:
  // `final c = CharacterService(); await c.ready;` works inside testWidgets
  // without runAsync, and runAsync is only for real I/O. CharacterService only
  // touches SharedPreferences, which is mocked in setUp below - the file used to
  // do neither, so its second case awaited a platform channel reply inside
  // runAsync and never got one ("CharacterService.ready never completed inside
  // runAsync", build 50341669036).
  Future<CharacterService> service() async {
    final chars = CharacterService();
    await chars.ready;
    return chars;
  }

  // The fonts are a file load, and this file used to do it inside every test.
  // Under the build job's single pool (flutter test --concurrency=2 over the
  // whole suite) the second case hung for the full ten-minute file timeout in
  // the middle of that load, while the same file passed in the verify shards.
  // Loading once, before any test body, removes the repeated contention and
  // changes nothing the tests assert.
  setUpAll(loadRenderFonts);

  // Without this the plugin has no handler and every SharedPreferences call in
  // CharacterService._load() waits on a platform reply that a widget test never
  // sends. Every other render test in this suite does the same.
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> mount(WidgetTester t, {required double avg, required int count}) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    // Named steps, and a real-time cap on each: a ten-minute file timeout says
    // only that something never came back. This says which call it was.
    final sw = Stopwatch()..start();
    void step(String what) {
      // ignore: avoid_print
      print('RATINGZERO ${sw.elapsedMilliseconds}ms $what');
    }
    step('start');
    final chars = await service();
    final s = SeriesModel.fromJson({
      'id': 's',
      'slug': 's',
      'title': "I Returned with the Wolf King's Twins",
      'totalEpisodes': 3,
      'releaseYear': 2026,
      'ratingAvg': avg,
      'ratingCount': count,
    });
    await t.pumpWidget(ProviderScope(
      overrides: [
        seriesDetailProvider('s')
            .overrideWith((ref) async => SeriesDetailData(series: s)),
      ],
      child: MultiProvider(
        providers: [
          ChangeNotifierProvider<CharacterService>.value(value: chars),
        ],
        child: Sizer(
          builder: (context, orientation, deviceType) => MediaQuery(
            data: MediaQueryData(
                size: const Size(320, 640), textScaler: TextScaler.linear(1.0)),
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              darkTheme: AppTheme.darkTheme,
              themeMode: ThemeMode.dark,
              locale: const Locale('en'),
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
              home: SeriesDetailScreen(seriesId: 's', initial: s),
            ),
          ),
        ),
      ),
    ));
    step('widget pumped');
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    step('pump loop done');
    expect(t.takeException(), isNull);
  }

  testWidgets('an average with no ratings behind it prints no star',
      (t) async {
    await mount(t, avg: 4.5, count: 0);
    expect(find.textContaining('★'), findsNothing,
        reason: 'the meta row printed a rating for a series nobody rated: '
            'ratingAvg 4.5 with ratingCount 0');
  });

  testWidgets('a rated series still prints its star', (t) async {
    await mount(t, avg: 4.5, count: 3);
    expect(find.textContaining('★ 4.5'), findsOneWidget,
        reason: 'the count gate must not hide a rating that exists: '
            'ratingAvg 4.5 with ratingCount 3 printed no star');
  });
}
