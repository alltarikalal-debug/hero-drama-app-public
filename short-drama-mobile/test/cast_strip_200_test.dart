import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/models/drama/cast_member.dart';
import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/presentation/drama/series_detail_screen.dart';
import 'package:drama_now/providers/drama/drama_providers.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/services/drama/drama_service.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'support/render_fonts.dart';

final _key = GlobalKey();

SeriesModel series() => SeriesModel.fromJson({
      'id': 's',
      'slug': 's',
      'title': 'A Series',
      'totalEpisodes': 3,
      'releaseYear': 2026,
      'likeCount': 12,
    });

Widget app(Widget home, {double scale = 2.0}) => Sizer(
      builder: (context, _, __) => MediaQuery(
        data: MediaQueryData(
            size: const Size(320, 568),
            textScaler: TextScaler.linear(scale)),
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ThemeMode.dark,
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: home,
        ),
      ),
    );

void main() {
  setUpAll(() async {
    await loadRenderFonts();
  });

  for (final c in [(1.0, 'Ava Lin'), (1.0, 'Christopher Montgomery-Smith'), (2.0, 'Ava Lin'), (2.0, 'Christopher Montgomery-Smith')]) {
    final scale = c.$1;
    final want = c.$2;
    testWidgets('cast strip at ${scale}x $want', (t) async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      t.view.physicalSize = const Size(320, 568);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final chars = CharacterService();
      await chars.ready;
      final s = series();
      await t.pumpWidget(ProviderScope(
        overrides: [
          seriesDetailProvider('s').overrideWith(
            (ref) async => SeriesDetailData(
              series: s,
              cast: const [
                CastMember(id: 'c1', sortOrder: 0, personId: 'p1', personSlug: 'p1', personName: 'Ava Lin', characterName: 'Ling'),
                CastMember(id: 'c2', sortOrder: 1, personId: 'p2', personSlug: 'p2', personName: 'Christopher Montgomery-Smith', characterName: 'The Duke'),
                CastMember(id: 'c3', sortOrder: 2, personId: 'p3', personSlug: 'p3', personName: 'Bo', characterName: ''),
                CastMember(id: 'c4', sortOrder: 3, personId: 'p4', personSlug: 'p4', personName: '李梦琪', characterName: '月'),
              ],
            ),
          ),
        ],
        child: MultiProvider(
          providers: [ChangeNotifierProvider<CharacterService>.value(value: chars)],
          child: app(RepaintBoundary(key: _key, child: SeriesDetailScreen(seriesId: 's', initial: s)), scale: scale),
        ),
      ));
      for (var i = 0; i < 10; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }
      final target = find.text(want);
      await t.ensureVisible(target);
      for (var i = 0; i < 20; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      final name = t.renderObject<RenderParagraph>(find.text(want));
      final stripWidth = 320.0 - 8 * 3.2;
      expect(name.size.width, lessThanOrEqualTo(stripWidth + 0.5),
          reason: '$want is ${name.size.width} wide in a strip that gives '
              '$stripWidth');
      expect(name.didExceedMaxLines, isFalse,
          reason: '$want is ellipsised at ${scale}x in a 320 dp viewport');
      if (scale == 2.0 && want.contains('Montgomery')) {
        // two lines are allowed at 200%, never one clipped line
        expect(name.size.height, greaterThan(31.0),
            reason: 'a name wider than the strip has to wrap, not stay on one '
                'clipped line');
      }
    });
  }
}
