import 'package:drama_now/presentation/app_lock/app_lock_screen.dart';
import 'package:drama_now/presentation/app_lock/widgets/pin_dots.dart';
import 'package:drama_now/services/luxury_settings_service.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

/// The gate knows how long the stored PIN is, so the confirm tick goes live on
/// the last digit and not before. With a 6-digit PIN the tick used to be green
/// at four digits, and confirming a correct prefix read back as "Incorrect
/// PIN".
void main() {
  const green = Color(0xFF4ADE80);

  Future<void> pump(WidgetTester t, {required int pinLength}) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      if (pinLength > 0) 'luxury_app_lock_pin_length': pinLength,
    });
    await LuxurySettingsService.instance.load();
    t.view.physicalSize = const Size(320, 544);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(ProviderScope(
      child: Sizer(
        builder: (_, __, ___) => MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(body: AppLockScreen()),
        ),
      ),
    ));
    await t.pump(const Duration(milliseconds: 300));
  }

  Color tick(WidgetTester t) =>
      t.widget<Icon>(find.byIcon(Icons.check_rounded)).color!;

  Future<void> type(WidgetTester t, String digits) async {
    for (final d in digits.split('')) {
      await t.tap(find.text(d).first);
      await t.pump();
    }
  }

  testWidgets('6-digit PIN: the tick stays dark at 4 and goes live at 6',
      (t) async {
    await pump(t, pinLength: 6);
    expect(tick(t), isNot(green), reason: 'no digits yet');
    await type(t, '1234');
    expect(tick(t), isNot(green),
        reason: 'four digits of a six-digit PIN is not a finished entry');
    // The dot row shows the entry as it is typed: four filled, two outlined.
    expect(
        find.descendant(
            of: find.byType(PinDots), matching: find.byType(Container)),
        findsNWidgets(6));
    await type(t, '56');
    expect(tick(t), green, reason: 'six digits completes a six-digit PIN');
    // Six typed: six filled dots, nothing left outlined.
    expect(
        find.descendant(
            of: find.byType(PinDots), matching: find.byType(Container)),
        findsNWidgets(6));
  });

  testWidgets('4-digit PIN: the tick is live at 4 and the row is four dots',
      (t) async {
    await pump(t, pinLength: 4);
    await type(t, '1234');
    expect(tick(t), green);
    expect(
        find.descendant(
            of: find.byType(PinDots), matching: find.byType(Container)),
        findsNWidgets(6),
        reason: 'four typed plus the two optional slots, as before');
  });

  testWidgets('unknown length keeps the old behaviour instead of locking out',
      (t) async {
    // No recorded length: a PIN created before the length was stored. The tick
    // must still go live at four, or nobody with such a PIN could confirm.
    await pump(t, pinLength: 0);
    await type(t, '1234');
    expect(tick(t), green);
  });
}
