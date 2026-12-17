// The three titles that were cut at 2.0x now take two lines and the bar holds
// them. Measured at 320 en 2.0x before this change: each painted one line and
// ellipsised - "Purchase History" 297.1 needed into a 232 row, "Arena - Social"
// 309.1 into 240, "Recap - Gallery" 288.8 into 288 - while the bar had already
// grown to hold two.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/arena/arena_social_screen.dart';
import 'package:drama_now/presentation/character/recap_gallery_screen.dart';
import 'package:drama_now/presentation/purchase_history/purchase_history_screen.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

import 'support/render_fonts.dart';

void main() {
  setUpAll(loadRenderFonts);

  final screens = <String, (Widget, String)>{
    'purchase_history': (const PurchaseHistoryScreen(), 'Purchase History'),
    'recap_gallery': (const RecapGalleryScreen(), 'Recap · Gallery'),
    'arena_social': (const ArenaSocialScreen(), 'Arena · Social'),
  };

  for (final entry in screens.entries) {
    testWidgets('${entry.key}: the title takes two lines inside the bar',
        (t) async {
      const size = Size(320, 568);
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);
      await t.pumpWidget(Sizer(
        builder: (_, __, ___) => MediaQuery(
          data:
              const MediaQueryData(size: size, textScaler: TextScaler.linear(2)),
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: entry.value.$1,
          ),
        ),
      ));
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 150));
      }

      final bar = t.getRect(find.byType(AppBar).first);
      final title = find.text(entry.value.$2);
      expect(title, findsOneWidget, reason: 'the title is not in the tree');
      final para = t.renderObject<RenderParagraph>(title);
      final rect = t.getRect(title);

      expect(para.maxLines, 2,
          reason: 'the title is still limited to ${para.maxLines} line(s)');
      expect(para.didExceedMaxLines, isFalse,
          reason: '"${entry.value.$2}" still exceeds its lines: it is being '
              'cut rather than wrapped');
      expect(rect.bottom, lessThanOrEqualTo(bar.bottom + 0.5),
          reason: 'the second line runs past the bar: title bottom '
              '${rect.bottom.toStringAsFixed(1)} against bar bottom '
              '${bar.bottom.toStringAsFixed(1)}');
    });
  }
}
