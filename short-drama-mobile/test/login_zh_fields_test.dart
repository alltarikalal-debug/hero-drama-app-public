// The login screen's field labels are the first words a zh user types under.
//
// They carry no style of their own: the text comes from the theme's
// inputDecorationTheme labelStyle and hintStyle. Both were bare
// GoogleFonts.inter, which answers with a fontFamilyFallback of just that
// family and so drops the inherited AppType.fallback chain, and 邮箱 and 密码
// painted as vertical bars at zh 100% (design lane, 44,142 and 44,204).
//
// The detector is the same one as getting_started: loadRenderFonts registers
// the CJK stand-in under the first name in AppType.fallback, so a style that
// carries the chain paints the stand-in's full-width glyphs and one that does
// not paints Inter's narrower notdef. Each label must paint the chained width.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/auth/login_screen.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:drama_now/theme/typography.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

import 'support/render_fonts.dart';

const _size = Size(320, 568);

Future<void> _mount(WidgetTester t, double scale) async {
  t.view.physicalSize = _size;
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  await t.pumpWidget(Sizer(
    builder: (_, __, ___) => MediaQuery(
      data: MediaQueryData(size: _size, textScaler: TextScaler.linear(scale)),
      child: MaterialApp(
        theme: AppTheme.darkTheme,
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const LoginScreen(),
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
    text: TextSpan(text: text, style: style.copyWith(fontFamilyFallback: fallback)),
    textDirection: TextDirection.ltr,
    textScaler: TextScaler.linear(scale),
  )..layout();
  final w = painter.width;
  painter.dispose();
  return w;
}

const _noFace = <String>['NoFaceAtAll'];

void main() {
  setUpAll(loadRenderFonts);

  testWidgets('the login field labels reach a CJK face at zh 100%', (t) async {
    await _mount(t, 1.0);
    final l10n = lookupAppLocalizations(const Locale('zh'));
    final labelStyle = AppTheme.darkTheme.inputDecorationTheme.labelStyle!;
    for (final text in <String>[l10n.email, l10n.password]) {
      final finder = find.text(text);
      expect(finder, findsWidgets, reason: '"$text" is not on the login screen');
      final painted =
          (finder.evaluate().first.renderObject as RenderParagraph).size.width;
      final chained = _width(text, labelStyle, AppType.fallback, 1.0);
      final boxed = _width(text, labelStyle, _noFace, 1.0);
      expect(chained, isNot(closeTo(boxed, 0.5)),
          reason: 'the two references agree, so this case cannot discriminate');
      // 1.5 dp of slack: the field's label paints through Material's merged
      // label style, which is not byte-identical to the theme's. The
      // discrimination here is chained 32.0 against boxed 21.0, so 1.5 dp
      // still separates them with room to spare.
      expect((painted - boxed).abs(), greaterThan(5.0),
          reason: '"$text" paints ${painted.toStringAsFixed(1)} wide, close to '
              'the ${boxed.toStringAsFixed(1)} a style without the chain gives');
      expect(painted, closeTo(chained, 1.5),
          reason: '"$text" paints ${painted.toStringAsFixed(1)} wide, not the '
              '${chained.toStringAsFixed(1)} the chain gives');
    }
  });
}
