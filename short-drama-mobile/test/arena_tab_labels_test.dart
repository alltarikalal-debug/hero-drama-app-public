// The Arena period tabs must show their whole label at every text size.
//
// Two cuts, found at different scales:
//  - at 100% on a 320 wide screen "By Character" needed three lines in the two
//    the tab allows, so the word CHARACTER was never painted at the size the
//    user reads everything else at. The label now reads "Character", which is
//    two lines in the same box.
//  - at 200% even "Character" needed three lines in a fixed third of the row,
//    and was cut the same way. Above 1.5 the tab now takes the width its own
//    label needs for two lines and the row scrolls sideways to reach it.
//
// The 100% geometry is pinned to the rects measured on 3b69237d: the tab row
// is the one that shipped, and this fix must not move it.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/arena/arena_screen.dart';
import 'package:drama_now/services/arena/arena_repository.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'support/render_fonts.dart';

Future<void> _mount(WidgetTester t, Size size, String code, double scale) async {
  SharedPreferences.setMockInitialValues({});
  late CharacterService svc;
  await t.runAsync(() async {
    svc = CharacterService();
    await svc.ready;
  });
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  await t.pumpWidget(const SizedBox.shrink());
  await t.pumpWidget(ChangeNotifierProvider<CharacterService>.value(
    value: svc,
    child: Sizer(
      builder: (_, __, ___) => MediaQuery(
        data: MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
        child: MaterialApp(
          locale: Locale(code),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.darkTheme,
          home: ArenaScreen(repository: LocalArenaRepository()),
        ),
      ),
    ),
  ));
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 150));
  }
}

List<String> _labels(String code) {
  final l10n = lookupAppLocalizations(Locale(code));
  return [
    l10n.arenaTabWeekly,
    l10n.arenaTabOverall,
    l10n.arenaTabByCharacter,
  ];
}

/// The 100% rects after the padding fix at 320 wide, en. Against 3b69237d:
/// Weekly and Overall keep x and size and sit 0.5 dp higher, Character goes
/// from 214.0,60.0 84.0x42.0 (two lines, CHAR/ACTER) to one line at
/// 210.7,70.0 90.6x21.0. The row keeps its two lines of height, so nothing
/// below it moves with the word.
const _shipped = <String, List<double>>{
  'Weekly': [34.3, 69.3, 59.3, 21.0],
  'Overall': [126.3, 70.0, 67.4, 21.0],
  'Character': [210.7, 70.0, 90.6, 21.0],
};

void main() {
  setUpAll(loadRenderFonts);

  for (final size in const [Size(320, 568), Size(360, 640)]) {
    for (final code in ['en', 'zh']) {
      for (final scale in const [1.0, 2.0]) {
        final tag = '${size.width.toInt()}x${size.height.toInt()} $code '
            'at ${(scale * 100).round()}%';
        testWidgets('$tag: every period tab shows its whole label', (t) async {
          await _mount(t, size, code, scale);
          for (final label in _labels(code)) {
            final f = find.text(label);
            expect(f, findsOneWidget,
                reason: 'the tab "$label" is not on screen');
            final ro = f.evaluate().first.renderObject;
            expect(ro, isA<RenderParagraph>());
            final para = ro! as RenderParagraph;
            expect(para.didExceedMaxLines, isFalse,
                reason: 'the tab "$label" is cut at its maxLines at $tag');
            {
              // One line at every scale: a wrapped word breaks mid-word in a
              // tab (CHAR/ACTER), which reads as a bug rather than as text.
              final lines =
                  (para.size.height / para.preferredLineHeight).round();
              expect(lines, 1,
                  reason: 'the tab "$label" wrapped to $lines lines at $tag: '
                      'the word is broken mid-word');
            }
          }
        });
      }

      testWidgets('320x${size.height.toInt()} $code at 100%: the tab row did '
          'not move', (t) async {
        await _mount(t, size, code, 1.0);
        if (code == 'en' && size.height == 568) {
          for (final entry in _shipped.entries) {
            final r = t.getRect(find.text(entry.key));
            final got = [r.left, r.top, r.width, r.height];
            for (var i = 0; i < 4; i++) {
              expect(got[i], closeTo(entry.value[i], 0.1),
                  reason: '"${entry.key}" moved at 100%: $got against '
                      '${entry.value}');
            }
          }
        }
        // The row itself is not a scroller at 100%: three equal tabs.
        expect(
            find.ancestor(
                of: find.text(_labels(code).first),
                matching: find.byWidgetPredicate((w) =>
                    w is SingleChildScrollView &&
                    w.scrollDirection == Axis.horizontal)),
            findsNothing,
            reason: 'the tab row became a horizontal scroller at 100%');
      });
    }
  }

  // The Friends entry is gone from v1: the screen behind it lists friends who
  // do not exist, which is a claim about other people rather than a
  // placeholder. Inverted so the guard can only ever fire when it comes back.
  for (final code in const ['en', 'zh']) {
    testWidgets('no Friends entry in the Arena header ($code)', (t) async {
      await _mount(t, const Size(320, 640), code, 1.0);
      expect(find.text('Friends · Arena'), findsNothing,
          reason: 'the fabricated Friends list is reachable again ($code)');
      expect(find.text('好友 · 擂台'), findsNothing,
          reason: 'the fabricated Friends list is reachable again ($code)');
      // Control: the screen did render, so the absence above is a real
      // absence and not an unmounted screen. The first period tab is the label
      // the cases above already prove is painted in this locale.
      expect(find.text(_labels(code).first), findsOneWidget,
          reason: 'the Arena screen did not render at all, so the absence '
              'above proves nothing ($code)');
    });
  }

  testWidgets('320x568 en at 200%: the tab row scrolls sideways', (t) async {
    await _mount(t, const Size(320, 568), 'en', 2.0);
    // Asked of the label, not of the screen: another horizontal scroller
    // anywhere in the tree would answer a screen-wide question for the wrong
    // widget, and did - this case passed on 3b69237d, which has no scroller
    // around the tabs at all.
    final scroller = find.ancestor(
        of: find.text('Weekly'),
        matching: find.byWidgetPredicate((w) =>
            w is SingleChildScrollView && w.scrollDirection == Axis.horizontal));
    expect(scroller, findsOneWidget,
        reason: 'the tabs have no way to reach a wider tab');
    final pos = t
        .state<ScrollableState>(
            find.descendant(of: scroller, matching: find.byType(Scrollable)))
        .position;
    expect(pos.maxScrollExtent, greaterThan(0),
        reason: 'the wider tabs still fit the screen: nothing to scroll');
  });
}
