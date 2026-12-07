// The recap gallery's two tab labels at 2.0x: whole, and the second one
// peeking so a viewer can see there is something to swipe to.
//
// At 2.0x on a 320 screen the two labels shared the row at 128.0 each and
// "Spoiler-free recap" needed 243.9, so it was cut even with maxLines 2
// (measured: didExceedMaxLines true). The row is scrollable above 1.5 now.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/character/recap_gallery_screen.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

import 'support/render_fonts.dart';

void main() {
  setUpAll(loadRenderFonts);

  Future<void> mount(WidgetTester t, double scale) async {
    const size = Size(320, 568);
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(Sizer(
      builder: (_, __, ___) => MediaQuery(
        data:
            MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          locale: const Locale('en'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const RecapGalleryScreen(),
        ),
      ),
    ));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 150));
    }
  }

  for (final scale in <double>[1.0, 2.0]) {
    testWidgets('recap tabs at ${scale}x are whole', (t) async {
      await mount(t, scale);
      for (final label in <String>['Spoiler-free recap', 'Scene gallery']) {
        final finder = find.text(label);
        expect(finder, findsOneWidget, reason: '"$label" is not in the tree');
        final para = t.renderObject<RenderParagraph>(finder);
        expect(para.didExceedMaxLines, isFalse,
            reason: '"$label" is still cut at ${scale}x: '
                '${para.size.width.toStringAsFixed(1)} wide, '
                '${para.getBoxesForSelection(TextSelection(baseOffset: 0, extentOffset: label.length)).length} line(s)');
      }
    });
  }

  testWidgets('recap tabs at 2.0x: the second one peeks', (t) async {
    await mount(t, 2.0);
    final second = t.getRect(find.text('Scene gallery'));
    expect(second.left, lessThan(320),
        reason: 'the second tab starts at ${second.left.toStringAsFixed(1)}, so '
            'nothing shows it exists');
    expect(second.left, greaterThan(0),
        reason: 'the second tab is flush left, so the row did not scroll: '
            '${second.left.toStringAsFixed(1)}');
  });
}
