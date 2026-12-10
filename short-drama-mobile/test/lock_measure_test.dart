import 'package:drama_now/presentation/app_lock/app_lock_screen.dart';
import 'package:drama_now/presentation/app_lock/widgets/pin_dots.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

/// Where the lock screen's parts actually land, in screen coordinates, so a
/// claim about the group being centred can be checked instead of asserted.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  for (final w in const [320.0, 800.0]) {
    testWidgets('lock layout ${w.toInt()}', (t) async {
      t.view.physicalSize = Size(w, w * 1.7);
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

      Rect r(Finder f) => t.getRect(f.first);
      final icon = r(find.byIcon(Icons.lock_rounded));
      final dots = r(find.byType(PinDots));
      final pads = find.byType(TextButton);
      final all = [for (var i = 0; i < pads.evaluate().length; i++) r(pads.at(i))];
      final firstPad = all.first;
      final lastPad = all[all.length - 2]; // last keypad row's last key
      final forgot = all.last; // the Forgot PIN button
      final blockTop = icon.top;
      final blockBottom = forgot.bottom;
      final h = w * 1.7;
      // ignore: avoid_print
      print('LOCK${w.toInt()} icon=${icon.top.toStringAsFixed(1)} '
          'title=${(icon.bottom + 14).toStringAsFixed(1)} '
          'dots=${dots.top.toStringAsFixed(1)}..${dots.bottom.toStringAsFixed(1)} '
          'padFirst=${firstPad.top.toStringAsFixed(1)} '
          'padLast=${lastPad.bottom.toStringAsFixed(1)} '
          'forgot=${forgot.top.toStringAsFixed(1)}..${forgot.bottom.toStringAsFixed(1)} '
          'block=${blockTop.toStringAsFixed(1)}..${blockBottom.toStringAsFixed(1)} '
          'topMargin=${blockTop.toStringAsFixed(1)} '
          'bottomMargin=${(h - blockBottom).toStringAsFixed(1)} '
          'screenH=${h.toStringAsFixed(1)}');
    });
  }
}
