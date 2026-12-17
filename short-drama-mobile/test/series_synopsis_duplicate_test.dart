// The series page printed its trial line twice.
//
// The page composes "Trial set: 3 bundled episodes, plays offline" from the
// episode count and prints it in the meta row under the title. The catalogue's
// synopsis carries its own copy of the same sentence, so one line lower the
// description opened with it again. Ruled 10 Dec: the meta row keeps it and the
// description loses the duplicate.
//
// This test fails on the tree before the fix: two widgets carry "Trial set:".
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

void main() {
  Future<CharacterService> service() async {
    late CharacterService chars;
    await Future<void>.delayed(Duration.zero);
    chars = CharacterService();
    await chars.ready;
    return chars;
  }

  testWidgets('the trial line prints once, in the meta row', (t) async {
    await loadRenderFonts();
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1.0;
    final chars = await t.runAsync(service);
    // The catalogue's own words, from assets/mock/series.json.
    final s = SeriesModel.fromJson({
      'id': 's',
      'slug': 's',
      'title': "I Returned with the Wolf King's Twins",
      'totalEpisodes': 3,
      'releaseYear': 2026,
      'trialSet': true,
      'synopsis': 'Werewolf romance. '
          'Trial set: 3 bundled episode(s) play offline.',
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

    expect(find.textContaining('Trial set:'), findsOneWidget,
        reason: 'the trial line is the page\'s own meta row; a second copy '
            'means the description repeats the line above it');
    // The description keeps its own words: the fix removes the duplicate
    // sentence, not the synopsis.
    expect(find.textContaining('Werewolf romance.'), findsOneWidget,
        reason: 'the synopsis lost its own first sentence');
    expect(t.takeException(), isNull);
  });
}
