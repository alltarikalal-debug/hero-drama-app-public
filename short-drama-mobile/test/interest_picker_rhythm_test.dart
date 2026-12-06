// Defect 166: the interest picker's block floated on a mostly empty page - the
// "Genres" heading sat 114 px below the subtitle above it.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/onboarding/interest_picker_screen.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await MockApi.instance.ensureLoaded();
  });

  for (final size in const [Size(320, 568), Size(412, 733)]) {
    testWidgets('the genre block sits under its subtitle '
        '(${size.width.toInt()}x${size.height.toInt()})', (t) async {
      GoogleFonts.config.allowRuntimeFetching = false;
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);
      const locale = Locale('en');
      await t.pumpWidget(Sizer(
        builder: (_, __, ___) => MaterialApp(
          locale: locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const InterestPickerScreen(),
        ),
      ));
      for (var i = 0; i < 12; i++) {
        await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 60)));
        await t.pump(const Duration(milliseconds: 60));
        t.takeException();
      }
      final l10n = lookupAppLocalizations(locale);
      final subtitle = find.text(l10n.interestPickerSubtitle);
      final heading = find.text(l10n.interestPickerGenres);
      expect(heading, findsOneWidget, reason: 'the genres heading did not render');
      final sub = t.getRect(subtitle.first);
      final head = t.getRect(heading);
      final gap = head.top - sub.bottom;
      expect(gap, lessThan(40),
          reason: 'the heading floats ${gap.toStringAsFixed(1)} px below its own '
              'subtitle, so the block reads as two loose pieces on an empty page');
    });
  }
}
