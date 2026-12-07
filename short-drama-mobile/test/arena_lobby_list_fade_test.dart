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

  testWidgets('1.0x: the list scrolls and there is still no fade', (t) async {
    await mount(t, const Size(320, 568), 1.0);
    expect(extent(t), greaterThan(0),
        reason: 'this case is only meaningful when the list scrolls');
    expect(find.byType(ShaderMask), findsNothing,
        reason: 'a fade appeared at 100%, where the design has none');
  });

  testWidgets('2.0x: the fade is short and does not reach a whole line',
      (t) async {
    await mount(t, const Size(320, 568), 2.0);
    expect(extent(t), greaterThan(0));
    expect(find.byType(ShaderMask), findsOneWidget,
        reason: 'the list scrolls at 2.0x and the cut line needs the fade');

    final fade = arenaListFadeHeight(
        t.element(find.byType(Scrollable).first));
    // The shortest line the list paints: a 11.5 sp label at 2.0x.
    final label = t.renderObject<RenderParagraph>(
        find.textContaining('power ceiling').first);
    final lineHeight = label.size.height / 2;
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
    await mount(t, const Size(800, 1280), 2.0);
    expect(extent(t), 0,
        reason: 'this case is only meaningful when the content fits');
    expect(find.byType(ShaderMask), findsNothing,
        reason: 'a fade says "more below" when there is nothing below');
  });
}
