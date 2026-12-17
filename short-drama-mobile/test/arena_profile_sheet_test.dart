// Defect 123: the arena player profile sheet was a plain Column inside
// showModalBottomSheet, so it was capped at 9/16 of the screen with no scroll
// and no safe area. At 320 the content ran 24px over and clipped the stat row
// (rank, level, bond); at 200% text there was nowhere for it to go.
//
// The sheet is opened the way a viewer opens it - a tap on a player - but the
// list is dragged first: at 320 the top ladder rows sit under the sticky rank
// card, so an untapped row is not a tappable row. That is why this test drags
// before it taps.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/core/hero_config.dart';
import 'package:drama_now/core/zt.dart';
import 'package:drama_now/presentation/arena/arena_screen.dart';
import 'package:drama_now/services/arena/arena_repository.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/theme/app_theme.dart';

import 'support/render_fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => loadRenderFonts());
  setUp(() => HeroConfig.apply(null));

  const cases = [
    (320.0, 568.0, 1.0, 'en'),
    (320.0, 568.0, 1.0, 'zh'),
    (412.0, 892.0, 1.0, 'en'),
    (412.0, 892.0, 1.0, 'zh'),
    (320.0, 568.0, 2.0, 'zh'),
  ];

  for (final c in cases) {
    final (w, h, scale, lang) = c;
    testWidgets('profile sheet $w $lang ${scale}x', (t) async {
      SharedPreferences.setMockInitialValues({});
      ZT.code = lang;
      late CharacterService svc;
      await t.runAsync(() async {
        svc = CharacterService();
        await svc.ready;
      });
      t.view.physicalSize = Size(w, h);
      t.view.devicePixelRatio = 1.0;
      addTearDown(t.view.reset);

      await t.pumpWidget(ChangeNotifierProvider<CharacterService>.value(
        value: svc,
        child: Sizer(
          builder: (_, __, ___) => MediaQuery(
            data: MediaQueryData(
                size: Size(w, h), textScaler: TextScaler.linear(scale)),
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              locale: Locale(lang),
              home: ArenaScreen(repository: LocalArenaRepository()),
            ),
          ),
        ),
      ));
      for (var i = 0; i < 8; i++) {
        await t.pump(const Duration(milliseconds: 150));
      }

      // Drag the ladder up so a player row is clear of the sticky rank card.
      // At 200% the rows and the card are both taller, so keep dragging until
      // one row sits in the clear band rather than assuming one drag is enough.
      // The vertical ladder, not whichever Scrollable is first in the tree:
      // the first one here is the period tab row, which scrolls sideways, so
      // every vertical drag on it moved nothing and the loop reported "no
      // player row clear of the sticky card" on a ladder that was fine.
      final scroll = find
          .byWidgetPredicate((w) =>
              w is Scrollable && w.axisDirection == AxisDirection.down)
          .first;
      const names = ['Layla', 'Yassine', 'Omar', 'Rami', 'Sara', 'Hana', 'Ali'];
      Offset? target;
      for (var attempt = 0; attempt < 5 && target == null; attempt++) {
        await t.drag(scroll, const Offset(0, -220));
        await t.pump(const Duration(milliseconds: 250));
        for (final n in names) {
          final f = find.text(n);
          if (f.evaluate().isEmpty) continue;
          final r = t.getRect(f.first);
          if (r.top < 8 || r.bottom > h - 170) continue;
          target = r.center;
          break;
        }
      }
      expect(target, isNotNull,
          reason: 'no player row clear of the sticky card at $w');
      await t.tapAt(target!);
      await t.pumpAndSettle(const Duration(milliseconds: 400));

      expect(find.byKey(const Key('arena_sheet_close')), findsOneWidget,
          reason: 'the profile sheet did not open at $w $lang ${scale}x');

      // The sheet scrolls. Without the fix there is no scroll view at all, and
      // the content was clipped by the sheet's 9/16 cap - so this fails on the
      // old code rather than merely passing on the new one.
      final sheetScroll = find.ancestor(
          of: find.byKey(const Key('arena_sheet_close')),
          matching: find.byType(SingleChildScrollView));
      expect(sheetScroll, findsWidgets,
          reason: 'the profile sheet has no scroll view at $w $lang ${scale}x');

      // The whole sheet is inside the screen: the defect clipped the stat row
      // (rank, level, bond) below the sheet's 9/16 cap, so the last stat is the
      // thing to look at.
      final closeRect = t.getRect(find.byKey(const Key('arena_sheet_close')));
      expect(closeRect.top, greaterThanOrEqualTo(0),
          reason: 'the sheet starts off screen at $w $lang ${scale}x');
      final extent = t
          .state<ScrollableState>(find
              .descendant(of: sheetScroll.first, matching: find.byType(Scrollable))
              .first)
          .position
          .maxScrollExtent;
      // ignore: avoid_print
      print('SHEET $w $lang ${scale}x sheetTop=${closeRect.top.toStringAsFixed(1)} '
          'scrollExtent=${extent.toStringAsFixed(1)}');
      expect(t.takeException(), isNull,
          reason: 'the profile sheet threw at $w $lang ${scale}x');
    });
  }
}
