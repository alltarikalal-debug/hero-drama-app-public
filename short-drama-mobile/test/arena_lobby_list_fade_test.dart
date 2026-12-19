// The lobby list's bottom fade: above 1.5x and only when there is something
// below the fold, drawn inside the list's clip so it dims the line the clip
// cuts instead of hiding a row. Below 1.5x, and on a surface where the content
// already fits, nothing is drawn.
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

  Future<void> mount(WidgetTester t, Size size, double scale) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(Sizer(
      builder: (_, __, ___) => MediaQuery(
        data: MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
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
  }

  double extent(WidgetTester t) =>
      t.state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .maxScrollExtent;

  // Ruled by Main 10 Dec: the fold cuts a row at 100% exactly as it does at
  // 200%, so the fade runs at every scale. This case used to assert the
  // opposite, which is why it changed with the fix rather than around it.
  testWidgets('1.0x: the list scrolls, so the fold fades', (t) async {
    await mount(t, const Size(320, 568), 1.0);
    expect(extent(t), greaterThan(0),
        reason: 'this case is only meaningful when the list scrolls');
    expect(find.byType(ShaderMask), findsOneWidget,
        reason: 'the list scrolls at 100% and the row at the fold is cut flat '
            'without the fade');
  });

  testWidgets('2.0x: the fade is short and does not reach a whole line',
      (t) async {
    await mount(t, const Size(320, 568), 2.0);
    expect(extent(t), greaterThan(0));
    expect(find.byType(ShaderMask), findsOneWidget,
        reason: 'the list scrolls at 2.0x and the cut line needs the fade');

    final fade = arenaListFadeHeight(
        t.element(find.byType(Scrollable).first));
    // The shortest line the list paints: a 10.5 sp badge at 2.0x, taken from
    // the top of the list so the probe exists at every cell. A label further
    // down is not built at 2.0x, and a probe that finds nothing is not a
    // measurement. The line count comes from the paragraph's own boxes, so the
    // probe does not depend on how many lines this copy takes at this cell.
    final label = t.renderObject<RenderParagraph>(
        find.textContaining('Simulated rivals').first);
    final labelText = (label.text as TextSpan).toPlainText();
    final labelBoxes = label.getBoxesForSelection(
        TextSelection(baseOffset: 0, extentOffset: labelText.length));
    final lineHeight =
        label.size.height / (labelBoxes.isEmpty ? 1 : labelBoxes.length);
    expect(fade, lessThan(lineHeight),
        reason: 'a ${fade.toStringAsFixed(1)} dp fade against a '
            '${lineHeight.toStringAsFixed(1)} dp line covers a whole line');
  });

  testWidgets('2.0x: the pinned card and CTA are outside the fade', (t) async {
    await mount(t, const Size(320, 568), 2.0);
    final mask = find.byType(ShaderMask);
    expect(mask, findsOneWidget);
    expect(
        find.descendant(
            of: mask, matching: find.byKey(const ValueKey('arena-rounds-card'))),
        findsNothing,
        reason: 'the rounds card is inside the faded subtree');
    expect(
        find.descendant(
            of: mask, matching: find.byKey(const ValueKey('arena-start-round'))),
        findsNothing,
        reason: 'the start button is inside the faded subtree');
  });

  testWidgets('2.0x on a surface where everything fits: no fade', (t) async {
    // 800x1280 was the surface this case used until the mode tiles started
    // stacking above 1.5x to hold their labels. Stacking costs 66 dp at this
    // cell, so the content no longer fits there and the fade it now draws is
    // the right answer, not a regression. The surface moved up to the smallest
    // one that fits the whole lobby at 2.0x, and the case still fails on the
    // surface below it (800x1280: 66 dp of scroll, fade drawn).
    await mount(t, const Size(800, 1440), 2.0);
    expect(extent(t), 0,
        reason: 'this case is only meaningful when the content fits');
    expect(find.byType(ShaderMask), findsNothing,
        reason: 'a fade says "more below" when there is nothing below');
  });
}
