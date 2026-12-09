// The rest of the theme's own styles, in zh.
//
// The TextTheme is chained at the theme level (_buildTextTheme().apply(
// fontFamilyFallback: AppType.fallback)), so any Text that names no family is
// fine. The component themes are not covered by that apply: each builds its
// own style, and a bare GoogleFonts.inter there answers with a fallback of just
// the Inter weight family. The bottom bar's labels, the tooltip, the snackbar
// body, the slider's value bubble and AppTheme.dataTextStyle were all bare, so
// each painted notdef for any zh string drawn through it.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:drama_now/theme/typography.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/render_fonts.dart';

const _size = Size(360, 640);
const _noFace = <String>['NoFaceAtAll'];

double _width(String text, TextStyle style, List<String> fallback) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style.copyWith(fontFamilyFallback: fallback)),
    textDirection: TextDirection.ltr,
  )..layout();
  final w = painter.width;
  painter.dispose();
  return w;
}

void main() {
  setUpAll(loadRenderFonts);

  for (final theme in <String, ThemeData>{
    'dark': AppTheme.darkTheme,
    'light': AppTheme.lightTheme,
  }.entries) {
    test('every component style in the ${theme.key} theme carries the chain',
        () {
      final t = theme.value;
      final styles = <String, TextStyle?>{
        'bottom bar selected label': t.bottomNavigationBarTheme.selectedLabelStyle,
        'bottom bar unselected label':
            t.bottomNavigationBarTheme.unselectedLabelStyle,
        'tooltip': t.tooltipTheme.textStyle,
        'snackbar': t.snackBarTheme.contentTextStyle,
        'slider value indicator': t.sliderTheme.valueIndicatorTextStyle,
        'data text': AppTheme.dataTextStyle(),
      };
      // A component theme the app does not set paints through the TextTheme,
      // which is chained at the theme level, so an absent style is not a hole.
      // Every style that IS set has to carry the chain.
      var checked = 0;
      for (final e in styles.entries) {
        final style = e.value;
        if (style == null) continue;
        checked++;
        expect(style.fontFamilyFallback, AppType.fallback,
            reason: 'the ${e.key} style carries ${style.fontFamilyFallback}, '
                'not the app\'s CJK chain');
      }
      // The dark theme is the one that sets these component themes; the light
      // theme leaves them to the TextTheme, so only the dark count is a floor.
      final floor = theme.key == 'dark' ? 4 : 1;
      expect(checked, greaterThanOrEqualTo(floor),
          reason: 'only $checked component styles are set in the '
              '${theme.key} theme, so this case no longer covers the surfaces '
              'it was written for');
    });
  }

  testWidgets('a snackbar body reaches a CJK face at zh 100%', (t) async {
    t.view.physicalSize = _size;
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    const text = '声音';
    await t.pumpWidget(MaterialApp(
      theme: AppTheme.darkTheme,
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (ctx) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () => ScaffoldMessenger.of(ctx)
                  .showSnackBar(const SnackBar(content: Text(text))),
              child: const Text('show'),
            ),
          ),
        ),
      ),
    ));
    await t.tap(find.text('show'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    final para =
        find.text(text).evaluate().first.renderObject as RenderParagraph;
    final painted = para.text.style!;
    expect(painted.fontFamilyFallback, AppType.fallback,
        reason: 'the snackbar body paints with ${painted.fontFamilyFallback}');
    final chained = _width(text, painted, AppType.fallback);
    final boxed = _width(text, painted, _noFace);
    expect(chained, isNot(closeTo(boxed, 0.5)),
        reason: 'the two references agree, so this case cannot discriminate');
    expect(para.getMaxIntrinsicWidth(double.infinity), closeTo(chained, 1.5),
        reason: 'the snackbar body paints '
            '${para.getMaxIntrinsicWidth(double.infinity).toStringAsFixed(1)}, '
            'not the ${chained.toStringAsFixed(1)} the chain gives');
  });
}
