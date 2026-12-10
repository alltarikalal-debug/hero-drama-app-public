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

/// `SeriesModel.trailerUrl` was carried by the catalogue and played by nothing:
/// an operator could upload a trailer and no viewer could ever reach it. The
/// series page now shows a Trailer control when, and only when, the series has
/// one. The negative case is the one that keeps a dead button off every series
/// that has no trailer, which is most of them.
///
/// Both cases live in one test on purpose. The first version split them and the
/// second test hung until the runner's ten-minute timeout: it built a second
/// CharacterService and loaded the render fonts a second time in the same file,
/// and one of those never completes on the test clock. One service, one font
/// load, two mounts is the harness this repo already runs green elsewhere.
void main() {
  Future<CharacterService> service() async {
    late CharacterService chars;
    await Future<void>.delayed(Duration.zero);
    chars = CharacterService();
    await chars.ready;
    return chars;
  }

  Future<void> mount(WidgetTester t, CharacterService chars,
      {String? trailerUrl}) async {
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1.0;
    final s = SeriesModel.fromJson({
      'id': 's',
      'slug': 's',
      'title': "I Returned with the Wolf King's Twins",
      'totalEpisodes': 3,
      'releaseYear': 2026,
      if (trailerUrl != null) 'trailerUrl': trailerUrl,
    });
    await t.pumpWidget(ProviderScope(
      key: ValueKey<String>('scope-${trailerUrl ?? 'none'}'),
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
            data: const MediaQueryData(
                size: Size(360, 800), textScaler: TextScaler.linear(1.0)),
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
  }

  testWidgets('the trailer control is offered when the series has a trailer '
      'and nowhere else', (t) async {
    await loadRenderFonts();
    final chars = await t.runAsync(service);
    await mount(t, chars!,
        trailerUrl: 'https://cdn.test/trailer.mp4');
    expect(find.byKey(const Key('series_trailer_button')), findsOneWidget,
        reason: 'the catalogue carries a trailer and nothing offers it');
    expect(t.takeException(), isNull);

    // A fresh tree: a ProviderScope's overrides are read when it is created, so
    // the second series gets its own scope rather than an updated one.
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump();
    await mount(t, chars, trailerUrl: null);
    expect(find.byKey(const Key('series_trailer_button')), findsNothing,
        reason: 'a trailer button on a series with no trailer is a dead '
            'control, and most series have none');
    expect(t.takeException(), isNull);
  });
}
