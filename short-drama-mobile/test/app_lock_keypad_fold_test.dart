// Defect 170: at 200% text on a 320x568 screen the 0 key and "Forgot PIN?"
// fell below the fold, so a PIN containing a zero could not be entered without
// discovering a scroll on the lock screen.
import 'package:drama_now/presentation/app_lock/app_lock_screen.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

Future<void> _pump(WidgetTester t, Size size, Locale locale, double scale) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  await t.pumpWidget(ProviderScope(
    child: Sizer(
      builder: (_, __, ___) => MaterialApp(
        theme: AppTheme.darkTheme,
        locale: locale,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: const Scaffold(body: AppLockScreen()),
      ),
    ),
  ));
  await t.pump(const Duration(milliseconds: 300));
  t.takeException();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  for (final locale in const [Locale('en'), Locale('zh')]) {
    testWidgets('the zero key and Forgot PIN stay on screen at 200% '
        '(${locale.languageCode})', (t) async {
      await _pump(t, const Size(320, 568), locale, 2.0);
      final zero = find.widgetWithText(TextButton, '0');
      expect(zero, findsOneWidget, reason: 'no zero key rendered');
      final zeroRect = t.getRect(zero);
      expect(zeroRect.bottom, lessThanOrEqualTo(568.0),
          reason: 'the 0 key ends at ${zeroRect.bottom} in a 568 frame');
      final forgot = find.text(
          locale.languageCode == 'zh' ? '忘记 PIN？' : 'Forgot PIN?');
      if (forgot.evaluate().isNotEmpty) {
        final forgotRect = t.getRect(forgot.first);
        expect(forgotRect.bottom, lessThanOrEqualTo(568.0),
            reason: 'Forgot PIN ends at ${forgotRect.bottom} in a 568 frame');
      }
      // And nothing overflows: the group is inside a scroll view, so an
      // overflow here would mean it was cut rather than scrolled.
      expect(t.takeException(), isNull);

      // Being on screen is not the same as being readable. The digit must fit
      // inside the row it is given and fill most of it: the fix for defect 170
      // capped the row at 200% and left 24 * k type in it, so every key showed
      // a middle band of its glyph - arcs instead of numbers - and this test
      // passed anyway because it only measured the key's rect.
      for (final d in ['1', '2', '3', '4', '5', '6', '7', '8', '9', '0']) {
        final key = find.widgetWithText(TextButton, d);
        if (key.evaluate().isEmpty) continue;
        final keyRect = t.getRect(key);
        final glyph = t.getRect(find.descendant(
            of: key, matching: find.byType(Text)));
        expect(glyph.height, lessThanOrEqualTo(keyRect.height + 0.5),
            reason: 'the "$d" glyph is taller than its key, so it is clipped');
        // The digit's type must not be scaled twice: the row height already
        // carries the text scale, and a Text that inherits the scaler on top of
        // that doubles the glyph into a clipped band. Measuring the box cannot
        // see that (the button constrains it), so the scaler is asserted
        // directly and the font size with it.
        final text = t.widget<Text>(find.descendant(
            of: key, matching: find.byType(Text)));
        expect(text.textScaler, TextScaler.noScaling,
            reason: 'the "$d" digit must not take the text scaler twice');
        expect(text.style?.fontSize, greaterThanOrEqualTo(18),
            reason: 'the "$d" digit is too small to read');
      }
    });
  }
}
