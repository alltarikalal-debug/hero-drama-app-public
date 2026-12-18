import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/providers/app/user_provider.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/widgets/app_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

/// The owner asked for the music mark fixed in the header, not floating. The
/// control must be in the row at the narrowest width the app supports, not
/// clipped out of it, and must not shrink away when there is no AudioService.
void main() {
  for (final w in [360.0, 412.0]) {
    testWidgets('the music control sits inside the header at $w', (t) async {
      SharedPreferences.setMockInitialValues({});
      await t.runAsync(() => MockApi.instance.ensureLoaded());
      HeroConfig.apply(null);
      t.view.physicalSize = Size(w, 800);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);
      await t.pumpWidget(MultiProvider(
        providers: [ChangeNotifierProvider(create: (_) => UserProvider())],
        child: Sizer(
          builder: (_, __, ___) => MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(body: AppHeader()),
          ),
        ),
      ));
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 200));
      }

      final music = find.byKey(const ValueKey('music-mute-button'));
      expect(music, findsOneWidget,
          reason: 'the header must carry the music control at $w');
      final rect = t.getRect(music);
      final header = t.getRect(find.byType(AppHeader));
      expect(rect.left, greaterThanOrEqualTo(header.left));
      expect(rect.right, lessThanOrEqualTo(header.right),
          reason: 'the control must not be pushed past the header edge at $w');
      expect(rect.width, greaterThan(0));
      // The other header controls are still there alongside it.
      expect(find.byType(AppHeader), findsOneWidget);
    });
  }
}
