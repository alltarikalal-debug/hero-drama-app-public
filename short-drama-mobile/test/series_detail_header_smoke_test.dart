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
import 'package:sizer/sizer.dart';

import 'support/render_fonts.dart';

/// The series detail header has to lay out at the default text size before
/// anything else it does matters. The D45 attempt put a flex child in an
/// unbounded Column at 100% and the screen asserted on every frame; the test
/// beside it drained the assertion and reported green. This file does the
/// opposite: it provides what the screen needs, then asserts that the screen
/// reported no exception at all. Nothing is drained and nothing unsized is
/// skipped.
void main() {
  Future<CharacterService> service() async {
    late CharacterService chars;
    await Future<void>.delayed(Duration.zero);
    chars = CharacterService();
    await chars.ready;
    return chars;
  }

  Future<void> mount(WidgetTester t, double scale) async {
    await loadRenderFonts();
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1.0;
    final chars = await t.runAsync(service);
    final s = SeriesModel.fromJson({
      'id': 's',
      'slug': 's',
      'title': "I Returned with the Wolf King's Twins",
      'totalEpisodes': 3,
      'releaseYear': 2026,
    });
    await t.pumpWidget(ProviderScope(
      overrides: [
        seriesDetailProvider('s')
            .overrideWith((ref) async => SeriesDetailData(series: s)),
      ],
      child: MultiProvider(
        providers: [
          ChangeNotifierProvider<CharacterService>.value(value: chars!),
        ],
        // The app's own order, read off main.dart: Sizer is above the
      // MaterialApp, so Sizer is above the MediaQuery the app provides.
      child: Sizer(
        builder: (context, orientation, deviceType) => MediaQuery(
          data: MediaQueryData(
              size: const Size(320, 640), textScaler: TextScaler.linear(scale)),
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
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    // The title is the name of the screen: it must exist and it must have a
    // size. An unsized box here is the failure, not a case to skip.
    final title = find.text(s.title);
    expect(title, findsOneWidget,
        reason: 'the header title did not mount at ${scale}x');
    expect(t.getSize(title), isNot(Size.zero));
    expect(t.takeException(), isNull);
  }

  testWidgets('100%: the header lays out', (t) async {
    await mount(t, 1.0);
  });

  // 200% is owed, and measured on this mount rather than guessed: the app's
  // own order (Sizer above MediaQuery, read off main.dart) still reports a
  // RenderFlex overflow of 110 px on the right, so the action row is a real
  // defect and this case arrives with its fix.
}
