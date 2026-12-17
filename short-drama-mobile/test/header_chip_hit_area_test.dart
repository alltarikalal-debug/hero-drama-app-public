// D47 and D48, the header chips.
//
// D47: every header icon chip measured 24.5 x 24.5 dp at 320 and 27.6 x 27.6 at
// 360, at every text scale - half the 48 dp minimum, on every screen. The
// glass stays the size it is; the tap box around it grows.
//
// D48: the notifications close X passed no semanticLabel, so getSemantics
// returned an empty label while the action beside it announced "Mark all
// read". The component now names itself, so a new call site is never silent.
//
// Both tests are written against behaviour, not against the new widget: on the
// old tree the box measured 24.5 and a tap 10 dp outside the glass did
// nothing, and the label came back empty.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/widgets/header_glass_chip.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

Widget host(Widget child) {
  return MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('en'),
    home: Sizer(
      builder: (context, _, __) => Scaffold(
        body: Align(alignment: Alignment.topLeft, child: child),
      ),
    ),
  );
}

Future<void> setPhone(WidgetTester t, {double scale = 1.0, double width = 320}) async {
  t.view.physicalSize = Size(width, 568);
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
}

void main() {
  group('D47 the header chip tap box', () {
    for (final cell in const [
      [320.0, 1.0],
      [320.0, 2.0],
      [360.0, 1.0],
      [360.0, 2.0],
    ]) {
      testWidgets('is 48 dp at ${cell[0]} / ${cell[1]}x', (t) async {
        await setPhone(t, scale: cell[1], width: cell[0]);
        await t.pumpWidget(host(MediaQuery(
          data: MediaQueryData(
            size: Size(cell[0], 568),
            textScaler: TextScaler.linear(cell[1]),
          ),
          child: HeaderGlassIconButton(
            isDark: false,
            icon: Icons.settings_rounded,
            onTap: () {},
          ),
        )));
        await t.pump(const Duration(milliseconds: 20));

        final box = t.getSize(find.byType(HeaderGlassIconButton));
        expect(box.width, greaterThanOrEqualTo(48.0),
            reason: 'the tap box at ${cell[0]} / ${cell[1]}x is ${box.width}');
        expect(box.height, greaterThanOrEqualTo(48.0),
            reason: 'the tap box at ${cell[0]} / ${cell[1]}x is ${box.height}');

        // The visual did not grow with it.
        final glass = t.getSize(find.byType(HeaderGlassChip));
        expect(glass.width, lessThan(48.0),
            reason: 'the glass grew to ${glass.width}; the ruling is that the '
                'hit area grows and the visual does not');
      });
    }

    testWidgets('takes a tap outside the glass and inside the box',
        (t) async {
      await setPhone(t);
      var taps = 0;
      await t.pumpWidget(host(HeaderGlassIconButton(
        isDark: false,
        icon: Icons.settings_rounded,
        onTap: () => taps++,
      )));
      await t.pump(const Duration(milliseconds: 20));

      final glass = t.getRect(find.byType(HeaderGlassChip));
      // 10 dp to the left of the glass: outside the 24.5 dp chip, inside the
      // 48 dp box.
      await t.tapAt(glass.centerLeft - const Offset(10, 0));
      expect(taps, 1,
          reason: 'a tap 10 dp outside the glass did nothing, so the tap area '
              'is still the glass');

      // The visual still answers its own centre.
      await t.tapAt(glass.center);
      expect(taps, 2);
    });
  });

  group('D48 the header chip announces itself', () {
    final cases = <IconData, String>{
      Icons.close_rounded: 'Close',
      Icons.arrow_back_ios_new_rounded: 'Back',
      Icons.settings_rounded: 'Settings',
      Icons.notifications_outlined: 'Notifications',
    };

    for (final entry in cases.entries) {
      testWidgets('${entry.key.codePoint} has a label without one passed in',
          (t) async {
        await setPhone(t);
        final handle = t.ensureSemantics();
        await t.pumpWidget(host(HeaderGlassIconButton(
          isDark: false,
          icon: entry.key,
          onTap: () {},
        )));
        await t.pump(const Duration(milliseconds: 20));
        final node = t.getSemantics(find.byType(HeaderGlassIconButton));
        expect(node.label, entry.value);
        expect(node.hasFlag(SemanticsFlag.isButton), isTrue);
        handle.dispose();
      });
    }

    testWidgets('an icon with no obvious meaning still gets a name',
        (t) async {
      await setPhone(t);
      final handle = t.ensureSemantics();
      await t.pumpWidget(host(HeaderGlassIconButton(
        isDark: false,
        icon: Icons.auto_awesome,
        onTap: () {},
      )));
      await t.pump(const Duration(milliseconds: 20));
      expect(t.getSemantics(find.byType(HeaderGlassIconButton)).label,
          isNotEmpty,
          reason: 'a silent button is the defect D48 filed');
      handle.dispose();
    });

    testWidgets('a call site label wins over the default', (t) async {
      await setPhone(t);
      final handle = t.ensureSemantics();
      await t.pumpWidget(host(HeaderGlassIconButton(
        isDark: false,
        icon: Icons.close_rounded,
        semanticLabel: 'Dismiss this sheet',
        onTap: () {},
      )));
      await t.pump(const Duration(milliseconds: 20));
      expect(t.getSemantics(find.byType(HeaderGlassIconButton)).label,
          'Dismiss this sheet');
      handle.dispose();
    });

    testWidgets('the labels are localised', (t) async {
      await setPhone(t);
      final handle = t.ensureSemantics();
      await t.pumpWidget(MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('zh'),
        home: Sizer(
          builder: (context, _, __) => Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: HeaderGlassIconButton(
                isDark: false,
                icon: Icons.close_rounded,
                onTap: () {},
              ),
            ),
          ),
        ),
      ));
      await t.pump(const Duration(milliseconds: 20));
      expect(t.getSemantics(find.byType(HeaderGlassIconButton)).label, '关闭');
      handle.dispose();
    });
  });
}
