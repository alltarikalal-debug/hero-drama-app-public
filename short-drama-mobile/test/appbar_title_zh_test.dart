// The AppBar titles, in zh.
//
// None of 品味测试, 回顾 · 画廊, 法律信息, 声音 or 任务 sets a style of its own:
// each paints through the theme's appBarTheme.titleTextStyle, and while that
// was a bare GoogleFonts.inter it answered with a fontFamilyFallback of just
// Inter, replacing the inherited AppType.fallback chain. Inter has no CJK
// glyph, so every one of those titles painted as empty boxes at zh 100%.
//
// Two checks, both on the mounted widget rather than on the source:
//  1. the style the paragraph actually paints with carries the whole
//     AppType.fallback chain;
//  2. where the harness can see it, the title paints at the chained width.
//     loadRenderFonts registers a subset CJK stand-in under the first name in
//     AppType.fallback, so a chained style paints its full-width glyphs and a
//     boxed one paints Inter's narrower notdef. The subset only holds the
//     characters the app's own strings use, and 测 and 试 are not among them:
//     a string containing them paints the test box font either way, so for
//     those the width cannot discriminate and check 1 carries the case.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:drama_now/theme/typography.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

import 'support/render_fonts.dart';

const _size = Size(320, 568);
const _noFace = <String>['NoFaceAtAll'];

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

Future<RenderParagraph> _mount(
    WidgetTester t, ThemeData theme, String title, double scale) async {
  t.view.physicalSize = _size;
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  await t.pumpWidget(Sizer(
    builder: (_, __, ___) => MediaQuery(
      data: MediaQueryData(size: _size, textScaler: TextScaler.linear(scale)),
      child: MaterialApp(
        theme: theme,
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        // No style argument: this is exactly what the boxed screens do.
        home: Scaffold(
            appBar: AppBar(title: Text(title)), body: const SizedBox()),
      ),
    ),
  ));
  await t.pump();
  final finder = find.text(title);
  expect(finder, findsWidgets, reason: '"$title" did not mount');
  return finder.evaluate().first.renderObject as RenderParagraph;
}

void main() {
  setUpAll(loadRenderFonts);

  final titles = <String>[
    '品味测试', // taste_quiz
    '回顾 · 画廊', // recap_gallery
    '法律信息', // legal_hub
    '声音', // sound_settings
    '任务', // missions
    '编辑资料', // edit_profile
    '你的金币', // coin_history
  ];

  for (final theme in <String, ThemeData>{
    'dark': AppTheme.darkTheme,
    'light': AppTheme.lightTheme,
  }.entries) {
    for (final scale in <double>[1.0, 2.0]) {
      testWidgets(
          'an unstyled AppBar title reaches a CJK face '
          '(${theme.key} theme, zh ${(scale * 100).round()}%)', (t) async {
        final style = theme.value.appBarTheme.titleTextStyle!;
        for (final text in titles) {
          final para = await _mount(t, theme.value, text, scale);
          final paintedStyle = para.text.style!;
          expect(paintedStyle.fontFamilyFallback, AppType.fallback,
              reason: '"$text" paints with '
                  '${paintedStyle.fontFamilyFallback}, not the app\'s CJK '
                  'chain: a style without it shows empty boxes to a zh user');

          // At 200% an AppBar title is ellipsized inside the bar (回顾 · 画廊
          // paints 129.5 of the 192.7 its glyphs need at 320 dp wide), so the
          // painted width there measures the clip, not the face. The chain
          // assertion above is what carries 200%.
          if (scale != 1.0) continue;
          final painted = para.size.width;
          final chained = _width(text, style, AppType.fallback, scale);
          final boxed = _width(text, style, _noFace, scale);
          if ((chained - boxed).abs() > 0.5) {
            expect((painted - boxed).abs(), greaterThan(5.0),
                reason: '"$text" paints ${painted.toStringAsFixed(1)} wide, '
                    'close to the ${boxed.toStringAsFixed(1)} a style without '
                    'the chain gives');
            expect(painted, closeTo(chained, 1.5),
                reason: '"$text" paints ${painted.toStringAsFixed(1)} wide, '
                    'not the ${chained.toStringAsFixed(1)} the chain gives');
          }
        }
      });
    }
  }
}
