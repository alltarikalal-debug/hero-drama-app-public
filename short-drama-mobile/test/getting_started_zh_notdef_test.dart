// The first screen a new viewer sees, in Chinese, must paint real words.
//
// google_fonts answers a bare GoogleFonts.inter() with a fontFamilyFallback of
// just that family, and a non-null fallback on a style replaces the inherited
// chain on merge. So a bare style drops AppType.fallback, neither Inter nor
// Cinzel has a CJK glyph, and the CTA label and the legal line painted as
// notdef boxes at 100% and 200%. A RichText inherits no DefaultTextStyle at
// all, so the legal line's spans have to carry the chain themselves.
//
// The detector: loadRenderFonts registers the CJK stand-in under the first name
// in AppType.fallback, so a style that carries the chain paints real glyphs and
// one that does not paints the test face's boxes. A box is a square of the font
// size, so a boxed string is measurably wider than the same string in a face
// that has the glyphs. Each case compares the painted width against the width
// the same string takes when its fallback names no face at all.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/onboarding/getting_started_screen.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:drama_now/theme/typography.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'support/render_fonts.dart';

const _size = Size(320, 568);

Future<void> _mount(WidgetTester t, double scale) async {
  t.view.physicalSize = _size;
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues(<String, Object>{});
  await t.pumpWidget(Sizer(
    builder: (_, __, ___) => MediaQuery(
      data: MediaQueryData(size: _size, textScaler: TextScaler.linear(scale)),
      child: MaterialApp(
        theme: AppTheme.darkTheme,
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const GettingStartedScreen(),
      ),
    ),
  ));
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 120));
    t.takeException();
  }
}

double _width(
    String text, TextStyle style, List<String> fallback, double scale) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: style.copyWith(fontFamilyFallback: fallback),
    ),
    textDirection: TextDirection.ltr,
    textScaler: TextScaler.linear(scale),
  )..layout();
  final w = painter.width;
  painter.dispose();
  return w;
}

const _noFace = <String>['NoFaceAtAll'];

double _paintedWidth(WidgetTester t, Finder f) =>
    (f.evaluate().first.renderObject as RenderParagraph).size.width;

void main() {
  setUpAll(loadRenderFonts);

  for (final scale in const [1.0, 2.0]) {
    final label = scale == 1.0 ? '100%' : '200%';
    testWidgets('getting_started paints the zh CTA label at $label',
        (t) async {
      await _mount(t, scale);
      final l10n = lookupAppLocalizations(const Locale('zh'));
      final finder = find.text(l10n.getStarted);
      expect(finder, findsOneWidget);
      final painted = _paintedWidth(t, finder);
      final style = AppType.body(
          fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: 0.3);
      final chained = _width(l10n.getStarted, style, AppType.fallback, scale);
      final boxed = _width(l10n.getStarted, style, _noFace, scale);
      expect(chained, isNot(closeTo(boxed, 0.5)),
          reason: 'the two references agree, so this case cannot tell a chained '
              'style from a boxed one');
      expect(painted, closeTo(chained, 0.5),
          reason: 'the zh CTA label paints ${painted.toStringAsFixed(1)} wide, '
              'not the ${chained.toStringAsFixed(1)} the chain gives and not the '
              '${boxed.toStringAsFixed(1)} a style without it gives, at $label');
    });

    // Only at the shipped scale: at 200% the intrinsic width read back on this
    // paragraph comes out at the 100% value, so the reference and the painted
    // number are not the same quantity there and the case cannot discriminate.
    // Stated as a limit rather than left to look covered. The CTA case above
    // does run at both scales.
    if (scale != 1.0) continue;
    testWidgets('getting_started paints the zh legal line at $label',
        (t) async {
      await _mount(t, scale);
      final l10n = lookupAppLocalizations(const Locale('zh'));
      final line = '${l10n.byContinuingYouAcceptOur}${l10n.termsOfService}'
          '${l10n.andAcknowledgeReceiptOfOur}${l10n.privacyPolicy}.';
      final rich = find.byWidgetPredicate((w) =>
          w is RichText &&
          w.text.toPlainText().startsWith(l10n.byContinuingYouAcceptOur));
      expect(rich, findsOneWidget,
          reason: 'the legal line is not on screen at $label');
      // The line is centred and wrapped, so its box width is the screen's, not
      // the text's: the intrinsic width is the string's own.
      final painted = (rich.evaluate().first.renderObject as RenderParagraph)
          .getMaxIntrinsicWidth(double.infinity);
      final style = AppType.body(fontSize: 12);
      final chained = _width(line, style, AppType.fallback, scale);
      final boxed = _width(line, style, _noFace, scale);
      expect(chained, isNot(closeTo(boxed, 0.5)),
          reason: 'the two references agree, so this case cannot tell a chained '
              'style from a boxed one');
      expect(painted, closeTo(chained, 0.5),
          reason: 'the zh legal line paints ${painted.toStringAsFixed(1)} wide, '
              'not the ${chained.toStringAsFixed(1)} the chain gives and not the '
              '${boxed.toStringAsFixed(1)} a style without it gives, at $label');
    });
  }
}
