import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/app_settings/widgets/language_selection_bottom_sheet.dart';
import 'package:drama_now/providers/app/locale_provider.dart';

/// The picker lists the seven main languages and ticks the one the user
/// actually picked, even when that language only changes the subtitle text.
void main() {
  testWidgets('the sheet lists seven languages and ticks the picked one',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(400, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final provider = LocaleProvider();
    await tester.pumpWidget(
      ChangeNotifierProvider<LocaleProvider>.value(
        value: provider,
        child: Sizer(
          builder: (context, orientation, screenType) => MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(
              body: LanguageSelectionBottomSheet(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    for (final name in const [
      'English',
      '中文',
      'Español',
      'العربية',
      'Français',
      'हिन्दी',
      'Português',
    ]) {
      expect(find.text(name), findsOneWidget, reason: '$name must be listed');
    }

    await tester.tap(find.text('Español'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(provider.preferredLanguage, 'es');
    expect(provider.locale?.languageCode, 'en');
  });
}
