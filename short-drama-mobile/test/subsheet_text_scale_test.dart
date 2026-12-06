// 200% on the two settings sub-sheets: the FAQ dialog and the notification
// sheet.
//
// The design lane checks these by eye at 100 and 200 percent. This is the
// instrument behind those numbers: mount the real settings screen, open the
// sheet the way its own row opens it, and count what the layout reports. Each
// case prints a SURVEY line so the CI log carries the measurement, and fails on
// any overflow, so "no overflow" is a result rather than an absence.
//
// The FAQ dialog was rebuilt for exactly this: the title used to run past the
// card and push the close button off the screen at 200%, so the cases below
// check the button is inside the card and that tapping it dismisses. A rect
// inside the screen is not the same as a working button.

import 'package:drama_now/presentation/app_settings/app_settings.dart';
import 'package:drama_now/presentation/app_settings/widgets/notification_settings_bottom_sheet.dart';
import 'package:drama_now/providers/app/locale_provider.dart';
import 'package:drama_now/providers/app/theme_provider.dart';
import 'package:drama_now/providers/app/user_provider.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

/// The two strings the rows are labelled with in English. The survey runs in
/// English because the settings screen is the app's own, and the sheet it
/// opens is the app's own; the Chinese face is the design lane's render.
const String kFaqRow = 'Frequently asked questions';
const String kNotificationsRow = 'Notifications';

const List<Size> kSizes = <Size>[
  Size(320, 640),
  Size(360, 640),
  Size(412, 915),
];

Future<void> pumpSettings(WidgetTester t, Size size, {double scale = 2.0}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  SizerUtil.setScreenSize(
    BoxConstraints.tightFor(width: size.width, height: size.height),
    Orientation.portrait,
  );
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);

  await t.pumpWidget(MultiProvider(
    providers: [
      ChangeNotifierProvider<UserProvider>(create: (_) => UserProvider()),
      ChangeNotifierProvider<LocaleProvider>(create: (_) => LocaleProvider()),
      ChangeNotifierProvider<ThemeProvider>(create: (_) => ThemeProvider()),
    ],
    child: MaterialApp(
      theme: AppTheme.darkTheme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: const AppSettings(),
    ),
  ));
  await t.pump(const Duration(milliseconds: 300));
  await t.pump(const Duration(milliseconds: 300));
  t.takeException();
}

Future<void> tapRow(WidgetTester t, String label) async {
  final f = find.text(label);
  await t.scrollUntilVisible(f, 120, scrollable: find.byType(Scrollable).first);
  await t.pump(const Duration(milliseconds: 200));
  await t.tap(f.first, warnIfMissed: false);
  await t.pump(const Duration(milliseconds: 600));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final size in kSizes) {
    final label = '${size.width.toInt()}x${size.height.toInt()}';

    testWidgets('the FAQ dialog lays out clean at 200% on $label', (t) async {
      final errors = <String>[];
      final previous = FlutterError.onError;
      FlutterError.onError = (details) => errors.add(details.toString());
      addTearDown(() => FlutterError.onError = previous);

      await pumpSettings(t, size);
      // Anything the settings screen itself reported is not this sheet's
      // subject; the survey above owns the screen.
      errors.clear();

      await tapRow(t, kFaqRow);
      final dialog = find.byType(Dialog);
      expect(dialog, findsOneWidget,
          reason: 'the FAQ row did not open a dialog');
      final card = t.getRect(dialog);

      final close =
          find.descendant(of: dialog, matching: find.byIcon(Icons.close));
      expect(close, findsOneWidget, reason: 'the dialog has no close button');
      final button = t.getRect(close);

      final title = t.widget<Text>(
          find.descendant(of: dialog, matching: find.text(kFaqRow)));

      final overflows =
          errors.where((e) => e.contains('overflowed by')).toList();
      final thrown = errors.where((e) => !e.contains('overflowed by')).toList();
      // ignore: avoid_print
      print('SURVEY FAQ @$label 200%: card ${card.size} at ${card.topLeft}, '
          'close ${button.size} at ${button.topLeft}, '
          'title maxLines ${title.maxLines}, ${overflows.length} overflows');

      expect(overflows, isEmpty,
          reason: 'the FAQ dialog overflows at 200% on $label: $overflows');
      expect(card.contains(button.center), isTrue,
          reason: 'the close button is outside the card at $label: '
              'card $card, button $button');
      expect(title.maxLines, 3,
          reason: 'the title is allowed ${title.maxLines} lines, so at 200% it '
              'ellipsises before the third line');

      await t.tap(close);
      await t.pump(const Duration(milliseconds: 600));
      expect(find.byType(Dialog), findsNothing,
          reason: 'tapping the close button did not dismiss the dialog');
      expect(thrown, isEmpty,
          reason: 'the FAQ dialog threw at $label: ${thrown.take(1)}');
    });

    testWidgets('the notification sheet lays out clean at 200% on $label',
        (t) async {
      final errors = <String>[];
      final previous = FlutterError.onError;
      FlutterError.onError = (details) => errors.add(details.toString());
      addTearDown(() => FlutterError.onError = previous);

      await pumpSettings(t, size);
      errors.clear();

      await tapRow(t, kNotificationsRow);
      final sheet = find.byType(NotificationSettingsBottomSheet);
      expect(sheet, findsOneWidget,
          reason: 'the Notifications row did not open its sheet');
      final box = t.getRect(sheet);

      final overflows =
          errors.where((e) => e.contains('overflowed by')).toList();
      final thrown = errors.where((e) => !e.contains('overflowed by')).toList();
      // ignore: avoid_print
      print('SURVEY NOTIFICATION SHEET @$label 200%: '
          '${box.size} at ${box.topLeft}, ${overflows.length} overflows');

      expect(overflows, isEmpty,
          reason: 'the notification sheet overflows at 200% on $label: '
              '$overflows');
      expect(box.height, greaterThan(0),
          reason: 'the sheet has no box to measure: $box');
      expect(thrown, isEmpty,
          reason: 'the notification sheet threw at $label: ${thrown.take(1)}');
    });
  }
}
