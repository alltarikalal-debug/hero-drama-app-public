// Defects 167 and 169 on the privacy settings screen.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/onboarding/privacy_settings_screen.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

const _sizes = <Size>[Size(320, 568), Size(412, 733)];
const _locales = <Locale>[Locale('en'), Locale('zh')];

Future<void> _pump(WidgetTester t, Size size, Locale locale,
    {ThemeData? theme}) async {
  GoogleFonts.config.allowRuntimeFetching = false;
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues(<String, Object>{});
  await t.pumpWidget(Sizer(
    builder: (_, __, ___) => MaterialApp(
      theme: theme ?? AppTheme.lightTheme,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const PrivacySettingsScreen(),
    ),
  ));
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 120));
    t.takeException();
  }
}

/// WCAG relative luminance and contrast, so the assertion is the rule and not a
/// colour constant.
double _channel(double v) =>
    v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();

double _lum(Color c) =>
    0.2126 * _channel(c.r) + 0.7152 * _channel(c.g) + 0.0722 * _channel(c.b);

double _contrast(Color a, Color b) {
  final la = _lum(a);
  final lb = _lum(b);
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

Future<void> _pumpScaled(WidgetTester t, Size size, Locale locale) async {
  GoogleFonts.config.allowRuntimeFetching = false;
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues(<String, Object>{});
  await t.pumpWidget(Sizer(
    builder: (_, __, ___) => MaterialApp(
      theme: AppTheme.lightTheme,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: const TextScaler.linear(2.0)),
        child: child!,
      ),
      home: const PrivacySettingsScreen(),
    ),
  ));
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 120));
    t.takeException();
  }
}

/// The fill behind [finder]: the nearest ancestor that paints a colour.
Color? _cardFill(WidgetTester t, Finder finder) {
  for (final element in t.elementList(
      find.ancestor(of: finder, matching: find.byType(DecoratedBox)))) {
    final deco = (element.widget as DecoratedBox).decoration;
    if (deco is BoxDecoration && deco.color != null) return deco.color;
  }
  return null;
}

void main() {
  for (final size in _sizes) {
    for (final locale in _locales) {
      final where =
          '${size.width.toInt()}x${size.height.toInt()} ${locale.languageCode}';

      testWidgets('the header row fits at 200% text ($where)', (t) async {
        await _pumpScaled(t, size, locale);
        final overflow = t.takeException();
        expect(overflow, isNull,
            reason: 'the header row must not overflow at 200% text, $where: '
                '$overflow');
        final row = t.getRect(find.byType(Row).first);
        final title = t.getRect(
            find.text(lookupAppLocalizations(locale).privacySettingsTitle));
        expect(title.right, lessThanOrEqualTo(row.right + 0.5),
            reason: 'the title runs past the row, $where');
        expect(title.left, greaterThanOrEqualTo(row.left - 0.5),
            reason: 'the title runs before the row, $where');
      });
    }
  }

  for (final size in _sizes) {
    for (final locale in _locales) {
      final where =
          '${size.width.toInt()}x${size.height.toInt()} ${locale.languageCode}';

      testWidgets('both consent buttons share one height ($where)', (t) async {
        await _pump(t, size, locale);
        final deny =
            t.getRect(find.byKey(const ValueKey('privacy_settings_deny')));
        final accept =
            t.getRect(find.byKey(const ValueKey('privacy_settings_accept')));
        expect(deny.height, closeTo(accept.height, 0.5),
            reason: 'the decision row is one row: Deny ${deny.height} against '
                'Accept ${accept.height}, $where');
        expect(deny.height, greaterThanOrEqualTo(44),
            reason: 'and tall enough to press, $where');
      });

      // Both themes, because the palette ruling sends the first-run flow down
      // whichever one the app is in: the dark theme is the app default, so a
      // light-only cell would leave the path he actually sees unmeasured.
      for (final theme in const ['light', 'dark']) {
        testWidgets(
            'the expanded disclosure reads at AA contrast ($where $theme)',
            (t) async {
          final data =
              theme == 'light' ? AppTheme.lightTheme : AppTheme.darkTheme;
          await _pump(t, size, locale, theme: data);
          // The analytics card's chevron opens the paragraph.
          // The card may sit below the fold at 320, so the chevron's own button
          // is called: the same closure a finger reaches.
          final buttons = t
              .widgetList<IconButton>(find.byType(IconButton))
              .where((b) => b.icon is AnimatedRotation)
              .toList();
          expect(buttons, isNotEmpty, reason: 'no disclosure chevron, $where');
          buttons.first.onPressed!();
          await t.pump(const Duration(milliseconds: 250));
          t.takeException();
          final l10n = lookupAppLocalizations(locale);
          final para = find.text(l10n.privacySettingsAnalyticsDetail);
          expect(para, findsOneWidget,
              reason: 'the paragraph did not expand, $where');
          final text = t.widget<Text>(para);
          final colour = text.style?.color;
          expect(colour, isNotNull,
              reason: 'the paragraph has no colour, $where');
          // The card fill is what the paragraph is painted on, so read it from
          // the tree instead of naming a constant: the first-run palette ruling
          // moved the card from the hardcoded AppTheme.ink to
          // colorScheme.surface, and a test that keeps measuring against the old
          // fill reports a contrast that no viewer sees.
          final card = _cardFill(t, para);
          expect(card, isNotNull,
              reason: 'the paragraph is not inside a filled card, $where');
          expect(card, data.colorScheme.surface,
              reason: 'the card fill is no longer colorScheme.surface, $where');
          final ratio = _contrast(colour!, card!);
          expect(ratio, greaterThanOrEqualTo(4.5),
              reason: 'the explanation of the tracker is $ratio:1 on the card, '
                  'under the 4.5:1 AA floor at 13px, $where $theme');
        });
      }
    }
  }
}
