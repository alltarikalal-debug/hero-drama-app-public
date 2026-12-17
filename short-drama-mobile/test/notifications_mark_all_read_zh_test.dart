// The notifications bar at 320: the title, and the mark-all-read action.
//
// Two defects lived in one widget, and the sweep missed both because the action
// only exists when hasUnread is true:
//  * it wrote GoogleFonts.inter(...) itself, so at zh it painted Flutter's
//    NO GLYPH boxes - the design lane saw five characters stacked one per line;
//  * as a text label it took the bar and the title got what was left. At 320 zh
//    200% the two-character title 通知 broke to 通 above 知, and in English
//    "Notifications" rendered N above o, below the visible bar. That is not a
//    title that wrapped: it is a title with almost no width.
//
// The action is now an icon (done_all) at every scale with the words in its
// semantics label, and the title carries a floor the actions cannot take, so no
// future action of any length can crush it.
//
// The English cell at 2.0x is measured and named rather than asserted away:
// "Notifications" needs 221.5 dp and the bar gives 194.7 with the action in it,
// so it takes two lines - which is what this app's bar titles do at 2.0x by
// design (appBarTitle allows two and appBarTitleHeight grows the bar for them;
// "Arena - Social" needs 309.1 of 240). What is asserted is that no cell is
// crushed: every title keeps the floor and at most two lines.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/notifications/notifications_screen.dart';
import 'package:drama_now/services/api/mock_api.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:drama_now/widgets/header_glass_chip.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'support/render_fonts.dart';

const _size = Size(320, 568);
const _floor = 0.40 * 320;

Future<void> _pump(WidgetTester t, double scale, Locale locale) async {
  t.view.physicalSize = _size;
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  await t.pumpWidget(Sizer(
    builder: (_, __, ___) => MediaQuery(
      data: MediaQueryData(size: _size, textScaler: TextScaler.linear(scale)),
      child: MaterialApp(
        theme: AppTheme.darkTheme,
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const NotificationsScreen(),
      ),
    ),
  ));
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
  // The list load is a real future off the mock service; the fake clock alone
  // never resolves it, so let the event loop run and pump again.
  await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
  for (var i = 0; i < 8; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadRenderFonts);

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await MockApi.instance.ensureLoaded();
  });

  for (final locale in const [Locale('zh'), Locale('en')]) {
    for (final scale in const [1.0, 1.5, 2.0]) {
      testWidgets('notifications title, ${locale.languageCode} at ${scale}x',
          (t) async {
        final l10n = lookupAppLocalizations(locale);
        await _pump(t, scale, locale);

        // The action is in the bar, or this case proves nothing about a bar
        // with an action in it.
        final action = find.byIcon(Icons.done_all_rounded);
        expect(action, findsOneWidget,
            reason: 'the mark-all-read action is not in the tree, so this test '
                'would pass on a screen with nothing unread and prove nothing');
        expect(find.bySemanticsLabel(l10n.notificationsMarkAllRead),
            findsOneWidget,
            reason: 'the icon action lost its words: a screen reader gets no '
                'label for mark-all-read');

        final title = find.text(l10n.notificationsScreenTitle);
        expect(title, findsOneWidget);
        final para = t.renderObject<RenderParagraph>(title);
        final plain = para.text.toPlainText();
        final boxes = para.getBoxesForSelection(
            TextSelection(baseOffset: 0, extentOffset: plain.length));
        // ignore: avoid_print
        print('TITLE ${locale.languageCode} @${scale}x: ${boxes.length} lines, '
            'need ${para.getMaxIntrinsicWidth(double.infinity).toStringAsFixed(1)} '
            'got ${para.size.width.toStringAsFixed(1)} floor $_floor');

        expect(para.size.width, greaterThanOrEqualTo(_floor - 0.5),
            reason: 'the title was crushed to ${para.size.width} dp at '
                '${scale}x, under the $_floor dp floor');
        expect(boxes.length, lessThanOrEqualTo(2),
            reason: 'the title broke into ${boxes.length} lines at ${scale}x: '
                '${boxes.map((b) => b.toRect().toString()).join(', ')}');
        // One line in every cell, and whole: the box is at least as wide as the
        // text needs, so nothing is cut or ellipsised. English used to be
        // "Notifications" at 221.5 dp of a 194.7 dp slot; the screen's own key
        // says "Alerts" instead, and the settings row keeps the longer word.
        expect(boxes.length, 1,
            reason: 'the title broke into ${boxes.length} lines at ${scale}x: '
                '${boxes.map((b) => b.toRect()).toList()}');
        expect(
            para.size.width + 0.5,
            greaterThanOrEqualTo(
                para.getMaxIntrinsicWidth(double.infinity)),
            reason: 'the title is not whole at ${scale}x: it needs '
                '${para.getMaxIntrinsicWidth(double.infinity)} and has '
                '${para.size.width}');

        // The action is on screen, so the title did not win its width by the
        // action being pushed out of the bar.
        final actionRect = t.getRect(action);
        expect(actionRect.left, greaterThanOrEqualTo(-0.5),
            reason: '$actionRect');
        expect(actionRect.right, lessThanOrEqualTo(_size.width + 0.5),
            reason: 'the action runs off the right edge: $actionRect');
        expect(t.takeException(), isNull);
      });
    }
  }

  // The action is wired, and the title cells do not prove that: a button with a
  // null callback paints the same. A full tap-through is not asserted here
  // because the mock's mark-all-read future does not settle under this
  // harness' fake clock. Named as a gap rather than left implied.
  testWidgets('the icon action carries the mark-all-read handler', (t) async {
    await _pump(t, 2.0, const Locale('zh'));
    final target = find.byWidgetPredicate(
        (w) => w is HeaderGlassIconButton && w.icon == Icons.done_all_rounded);
    expect(target, findsOneWidget);
    expect(t.widget<HeaderGlassIconButton>(target).onTap, isNotNull,
        reason: 'the mark-all-read icon has no handler, so it is decoration');
  });
}
