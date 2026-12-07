// The decorative marks on the first screen must stay inside the art area that
// clips them.
//
// The marks are offset in `.h`, a fraction of the screen, but they live in the
// art area, whose height is a flex share of the screen and not the screen. On
// 320x568 the area is 227.2 dp tall; on 320x640 it is 384.0. The same offsets
// that sit comfortably inside on 640 put the bottom × at y=-48.4, the circle at
// -51.4 and the dash exactly on the bottom edge on 568, and the Stack clips
// them. The fix holds each mark inside the area and must leave 640 untouched,
// so both are asserted here: inside on 568, and the exact 640 geometry pinned.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/onboarding/getting_started_screen.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'support/render_fonts.dart';

Future<void> _pump(WidgetTester t, Size size, double scale, Locale locale) async {
  await t.runAsync(loadRenderFonts);
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  SharedPreferences.setMockInitialValues(<String, Object>{});
  await t.pumpWidget(Sizer(
    builder: (_, __, ___) => MediaQuery(
      data: MediaQueryData(size: size, textScaler: TextScaler.linear(scale)),
      child: MaterialApp(
        theme: AppTheme.darkTheme,
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const GettingStartedScreen(),
      ),
    ),
  ));
  for (var i = 0; i < 6; i++) {
    await t.pump(const Duration(milliseconds: 120));
    t.takeException();
  }
}

/// The art area: the Stack the marks are Positioned in.
Finder _artArea() => find
    .ancestor(of: find.text('×').first, matching: find.byType(Stack))
    .first;

/// Every decorative mark, in the order the screen builds them:
/// ×, circle, ×, dash, circle, ×.
List<Rect> _marks(WidgetTester t, Finder stack) {
  final positioned =
      find.descendant(of: stack, matching: find.byType(Positioned));
  final rects = <Rect>[];
  for (final element in positioned.evaluate()) {
    final child = (element.widget as Positioned).child;
    rects.add(t.getRect(find.byWidget(child).first));
  }
  return rects;
}

void main() {
  for (final size in const [Size(320, 568), Size(320, 640)]) {
    for (final scale in const [1.0, 2.0]) {
      for (final locale in const [Locale('en'), Locale('zh')]) {
        final where = '${size.width.toInt()}x${size.height.toInt()} '
            '${scale == 1.0 ? '100%' : '200%'} ${locale.languageCode}';
        testWidgets('every decorative mark stays inside the art area at $where',
            (t) async {
          await _pump(t, size, scale, locale);
          final stack = _artArea();
          final area = t.getRect(stack);
          final marks = _marks(t, stack);
          expect(marks, hasLength(6), reason: 'the screen builds six marks');
          for (var i = 0; i < marks.length; i++) {
            final r = marks[i];
            expect(r.top, greaterThanOrEqualTo(area.top - 0.01),
                reason: 'mark $i paints above the art area at $where: top '
                    '${(r.top - area.top).toStringAsFixed(1)}');
            expect(r.bottom, lessThanOrEqualTo(area.bottom + 0.01),
                reason: 'mark $i paints below the art area at $where: bottom '
                    '${(r.bottom - area.top).toStringAsFixed(1)} vs '
                    '${area.height.toStringAsFixed(1)}');
          }
        });
      }
    }
  }

  // The tall phone is already correct, so the fix must not move a single mark
  // there. These are the rects measured on 43d3595b, before the clamp existed.
  // A mark that shifts by more than half a pixel means the clamp bit where it
  // had no business biting.
  const tallPins = <String, List<double>>{
    '100%': <double>[140.8, 179.2, 115.2, 256.0, 70.8, 76.0],
    '200%': <double>[140.8, 179.2, 115.2, 256.0, 70.8, 56.0],
  };
  for (final scale in const [1.0, 2.0]) {
    final label = scale == 1.0 ? '100%' : '200%';
    testWidgets('320x640 geometry is unchanged at $label', (t) async {
      await _pump(t, const Size(320, 640), scale, const Locale('en'));
      final stack = _artArea();
      final area = t.getRect(stack);
      final marks = _marks(t, stack);
      final want = tallPins[label]!;
      for (var i = 0; i < marks.length; i++) {
        expect(marks[i].top - area.top, closeTo(want[i], 0.5),
            reason: 'mark $i moved on 320x640 at $label: '
                '${(marks[i].top - area.top).toStringAsFixed(1)} vs '
                '${want[i].toStringAsFixed(1)}');
      }
    });
  }
}
