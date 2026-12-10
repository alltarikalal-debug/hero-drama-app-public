// The arena lobby's pinned bottom block: the rounds card and the start button
// are one unit outside the list's clip, so neither can be cut at any scale.
//
// Before: the rounds card lived inside the list. At 2.0x it sat below the fold
// and the list's clip sliced the copy mid-line, six dp above a red button.
// A card clipped at the fold looks broken however it was clipped.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/arena/arena_lobby_screen.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

import 'support/render_fonts.dart';

void main() {
  setUpAll(loadRenderFonts);

  for (final h in <double>[568, 640]) {
    for (final scale in <double>[1.0, 1.5, 2.0]) {
      testWidgets('arena lobby bottom block, 320x${h.toInt()} at ${scale}x',
          (t) async {
        final size = Size(320, h);
        t.view.physicalSize = size;
        t.view.devicePixelRatio = 1.0;
        addTearDown(t.view.reset);
        await t.pumpWidget(Sizer(
          builder: (_, __, ___) => MediaQuery(
            data: MediaQueryData(
                size: size, textScaler: TextScaler.linear(scale)),
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              locale: const Locale('en'),
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: const ArenaLobbyScreen(),
            ),
          ),
        ));
        for (var i = 0; i < 8; i++) {
          await t.pump(const Duration(milliseconds: 150));
        }

        final card = t.getRect(find.byKey(const ValueKey('arena-rounds-card')));
        final button =
            t.getRect(find.byKey(const ValueKey('arena-start-round')));
        final viewport = t.getRect(find.byType(Scrollable).first);

        expect(card.top, greaterThanOrEqualTo(viewport.bottom),
            reason: 'the rounds card starts at ${card.top.toStringAsFixed(1)}, '
                'inside the list viewport that ends at '
                '${viewport.bottom.toStringAsFixed(1)}');
        expect(card.bottom, lessThanOrEqualTo(h),
            reason: 'the rounds card runs to ${card.bottom.toStringAsFixed(1)} '
                'on a ${h.toInt()} screen');
        expect(button.bottom, lessThanOrEqualTo(h),
            reason: 'the button runs to ${button.bottom.toStringAsFixed(1)} on a '
                '${h.toInt()} screen');
        expect(button.top, greaterThanOrEqualTo(card.bottom),
            reason: 'the button starts at ${button.top.toStringAsFixed(1)} and '
                'the card ends at ${card.bottom.toStringAsFixed(1)}');

        for (final finder in <Finder>[
          find.textContaining('Rounds today'),
          find.textContaining('episodes a round'),
        ]) {
          expect(finder, findsOneWidget);
          final para = t.renderObject<RenderParagraph>(finder);
          final text = (para.text as TextSpan).toPlainText();
          expect(para.didExceedMaxLines, isFalse,
              reason: '"$text" is cut at ${scale}x');
          final boxes = para.getBoxesForSelection(
              TextSelection(baseOffset: 0, extentOffset: text.length));
          var inkRight = 0.0;
          for (final b in boxes) {
            if (b.right > inkRight) inkRight = b.right;
          }
          expect(inkRight, lessThanOrEqualTo(para.size.width + 1.0),
              reason: '"$text" paints to ${inkRight.toStringAsFixed(1)} in a '
                  '${para.size.width.toStringAsFixed(1)} box at ${scale}x');
        }

        final label = t.renderObject<RenderParagraph>(find.descendant(
            of: find.byKey(const ValueKey('arena-start-round')),
            matching: find.byType(Text)));
        final labelText = (label.text as TextSpan).toPlainText();
        expect(label.didExceedMaxLines, isFalse,
            reason: 'the CTA label "$labelText" is cut at ${scale}x');
        final labelBoxes = label.getBoxesForSelection(
            TextSelection(baseOffset: 0, extentOffset: labelText.length));
        var labelInk = 0.0;
        for (final b in labelBoxes) {
          if (b.right > labelInk) labelInk = b.right;
        }
        expect(labelInk, lessThanOrEqualTo(label.size.width + 1.0),
            reason: 'the CTA label paints to ${labelInk.toStringAsFixed(1)} in '
                'a ${label.size.width.toStringAsFixed(1)} box at ${scale}x');
      });
    }
  }
}
