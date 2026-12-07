// The settings rows, in zh.
//
// Profile's thirteen menu rows are ListTiles whose title Text sets only colour,
// size and weight: the family comes from listTileTheme.titleTextStyle. That was
// a bare GoogleFonts.inter, which answers with fontFamilyFallback [Inter_500]
// and so replaces the inherited AppType.fallback chain, and every row label -
// 伙伴：经典, 观影派对, 剪贴簿, 免费试用, 声音, 我的金币（250）, 购买记录,
// 关联账号, 奖励与金币, 我的列表, 设置, 账号与隐私, 法律信息 - painted notdef at
// zh 100%. legal_hub's rows and edit_profile's 邮箱 are the same builder.
//
// The dark theme sets listTileTheme; the light theme sets none, so a row there
// takes its family from the TextTheme instead. Both paths are asserted here, so
// this file goes green only when the row builder and the text theme are both
// chained.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:drama_now/theme/typography.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/render_fonts.dart';

const _size = Size(360, 640);
const _noFace = <String>['NoFaceAtAll'];

double _width(String text, TextStyle style, List<String> fallback, double scale) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style.copyWith(fontFamilyFallback: fallback)),
    textDirection: TextDirection.ltr,
    textScaler: TextScaler.linear(scale),
  )..layout();
  final w = painter.width;
  painter.dispose();
  return w;
}

/// The profile row shape: only colour, size and weight on the Text.
Widget _menuRow(String label) => ListTile(
      leading: const Icon(Icons.chevron_right_rounded),
      title: Text(label,
          style: TextStyle(
              color: AppTheme.textPrimaryDark,
              fontSize: 14,
              fontWeight: FontWeight.w600)),
    );

/// The edit_profile row shape: no style at all, with a subtitle.
Widget _plainRow(String label) =>
    ListTile(title: Text(label), subtitle: const Text('someone@example.com'));

Future<void> _mount(WidgetTester t, ThemeData theme, Widget row, double scale) async {
  t.view.physicalSize = _size;
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  await t.pumpWidget(MediaQuery(
    data: MediaQueryData(size: _size, textScaler: TextScaler.linear(scale)),
    child: MaterialApp(
      theme: theme,
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: Column(children: [row])),
    ),
  ));
  await t.pump();
}

RenderParagraph _para(WidgetTester t, String text) {
  final finder = find.text(text);
  expect(finder, findsWidgets, reason: '"$text" did not mount');
  return finder.evaluate().first.renderObject as RenderParagraph;
}

void main() {
  setUpAll(loadRenderFonts);

  final cases = <String, Widget Function(String)>{
    'profile row': _menuRow,
    'edit_profile row': _plainRow,
  };
  final labels = <String>['声音', '邮箱', '我的列表', '法律信息'];

  for (final theme in <String, ThemeData>{
    'dark': AppTheme.darkTheme,
    'light': AppTheme.lightTheme,
  }.entries) {
    for (final scale in <double>[1.0, 2.0]) {
      for (final shape in cases.entries) {
        testWidgets(
            'a ${shape.key} label reaches a CJK face '
            '(${theme.key} theme, zh ${(scale * 100).round()}%)', (t) async {
          for (final label in labels) {
            await _mount(t, theme.value, shape.value(label), scale);
            final para = _para(t, label);
            final painted = para.text.style!;
            expect(painted.fontFamilyFallback, AppType.fallback,
                reason: '"$label" paints with ${painted.fontFamilyFallback}, '
                    'not the app\'s CJK chain');
            if (scale != 1.0) continue;
            // A ListTile gives its title the full tile width, so the paragraph's
            // own box is 288 wide whatever the glyphs are. The ink is the
            // intrinsic width.
            final ink = para.getMaxIntrinsicWidth(double.infinity);
            final chained = _width(label, painted, AppType.fallback, scale);
            final boxed = _width(label, painted, _noFace, scale);
            if ((chained - boxed).abs() <= 0.5) continue;
            expect((ink - boxed).abs(), greaterThan(5.0),
                reason: '"$label" paints ${ink.toStringAsFixed(1)} wide, close '
                    'to the ${boxed.toStringAsFixed(1)} a style without the '
                    'chain gives');
            expect(ink, closeTo(chained, 1.5),
                reason: '"$label" paints ${ink.toStringAsFixed(1)}, not the '
                    '${chained.toStringAsFixed(1)} the chain gives');
          }
        });
      }
    }
  }
}
