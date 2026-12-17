// The onboarding screens, in zh, measured on the mounted tree.
//
// Both screens set their own text styles with a bare GoogleFonts.inter(...).
// google_fonts answers that with a fontFamilyFallback of just Inter, and a
// non-null fallback on a style replaces the inherited chain on merge - so
// every zh string on them painted as notdef boxes while the theme was fine.
// No theme change can reach a style the screen writes itself, which is why
// this test mounts the screen instead of the theme.
//
// One check, on what the paragraph actually paints: its fontFamilyFallback
// must carry the whole AppType.fallback chain. A paragraph count guards
// against a screen that renders nothing and passes.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/onboarding/privacy_consent_screen.dart';
import 'package:drama_now/presentation/onboarding/privacy_settings_screen.dart';
import 'package:drama_now/presentation/onboarding/variants/onboarding_variants.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:drama_now/theme/typography.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

import 'support/render_fonts.dart';

const _size = Size(320, 568);

Future<void> _mount(WidgetTester t, Widget screen, double scale) async {
  t.view.physicalSize = _size;
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  await t.pumpWidget(Sizer(
    builder: (_, __, ___) => MediaQuery(
      data: MediaQueryData(size: _size, textScaler: TextScaler.linear(scale)),
      child: MaterialApp(
        theme: AppTheme.darkTheme,
        locale: const Locale('zh'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: screen,
      ),
    ),
  ));
  for (var i = 0; i < 5; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
}

/// Every paragraph on the tree must paint with the chain. The style is read
/// off the RenderParagraph, so a chain applied anywhere above it counts and a
/// bare style written on the screen does not.
void _expectChain(WidgetTester t, String where) {
  final paras = t.allRenderObjects.whereType<RenderParagraph>().toList();
  expect(paras.length, greaterThan(3),
      reason: '$where rendered ${paras.length} paragraphs - nothing to measure');
  final bare = <String>[];
  for (final p in paras) {
    final text = p.text.toPlainText();
    // Spacers, zero-width marks and icon glyphs carry no text: an icon paints
    // from MaterialIcons at a private-use codepoint, and its paragraph has no
    // CJK chain by design. Everything that can paint a character is measured.
    final visible = text.replaceAll(
        RegExp(
            r'[\s\u200B-\u200D\uFEFF\uE000-\uF8FF\u{F0000}-\u{FFFFD}]',
            unicode: true),
        '');
    if (visible.isEmpty) continue;
    final fallback = p.text.style?.fontFamilyFallback ?? const <String>[];
    if (!AppType.fallback.every(fallback.contains)) {
      bare.add('"$text" -> $fallback');
    }
  }
  expect(bare, isEmpty,
      reason: '$where paints these without the CJK chain: ${bare.join('; ')}');
}

void main() {
  setUpAll(loadRenderFonts);

  for (final scale in <double>[1.0, 2.0]) {
    testWidgets('privacy consent zh paints the chain at ${scale}x', (t) async {
      await _mount(t, const PrivacyConsentScreen(), scale);
      _expectChain(t, 'privacy consent at ${scale}x');
    });

    testWidgets('privacy settings zh paints the chain at ${scale}x', (t) async {
      await _mount(t, const PrivacySettingsScreen(), scale);
      _expectChain(t, 'privacy settings at ${scale}x');
    });

    // ready_to_start is what the sweep calls this screen, but
    // ready_to_start_screen.dart is a 14-line stub returning OnboardingRouter,
    // and the text lives here. The first page is the one that mounts, and it
    // carries the welcome label, the app title and a description.
    testWidgets('ready to start zh paints the chain at ${scale}x', (t) async {
      await _mount(t, const Onboarding1Scaffold(), scale);
      _expectChain(t, 'ready to start at ${scale}x');
    });
  }
}
