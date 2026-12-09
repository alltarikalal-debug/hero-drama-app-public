// purchase_history, in zh, measured on the mounted tree.
//
// The empty-state body (l10n.purchaseHistoryUnavailable,
// 暂时无法获取购买记录，请稍后再试。) was one of the sweep's notdef hits: the
// screen wrote GoogleFonts.inter(...) itself, which answers with
// fontFamilyFallback: [Inter] and replaces the theme's chain on merge. The
// screen now goes through AppType.body, and this is the check that says so on
// the tree rather than in the source.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/purchase_history/purchase_history_screen.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:drama_now/theme/typography.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

import 'support/render_fonts.dart';

const _size = Size(320, 568);

void main() {
  setUpAll(loadRenderFonts);

  for (final scale in <double>[1.0, 2.0]) {
    testWidgets('purchase history zh paints the chain at ${scale}x', (t) async {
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
            home: const PurchaseHistoryScreen(),
          ),
        ),
      ));
      for (var i = 0; i < 5; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }

      final paras = t.allRenderObjects.whereType<RenderParagraph>().toList();
      expect(paras.length, greaterThan(3),
          reason: 'the screen rendered ${paras.length} paragraphs - nothing to '
              'measure, so a green here would prove nothing');
      final bare = <String>[];
      for (final p in paras) {
        final text = p.text.toPlainText();
        // Spacers, zero-width marks and icon glyphs paint no text.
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
          reason: 'purchase history at ${scale}x paints these without the CJK '
              'chain: ${bare.join('; ')}');
    });
  }
}
