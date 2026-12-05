// ignore_for_file: invalid_use_of_visible_for_testing_member
// Settings toggle rows: is the whole row the control, and does a screen
// reader get the label with its state? (audit item 50)
//
// For each of the four switch rows this taps the row's text, not the switch,
// and reports whether the value changed, the size of the tappable box, and the
// semantics the row exposes. A 46x28 switch inside a 292dp row passes every
// picture test and fails this one.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart' as pv;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/app_settings/app_settings.dart';
import 'package:drama_now/presentation/app_settings/widgets/settings_opacity_tap.dart';
import 'package:drama_now/providers/app/locale_provider.dart';
import 'package:drama_now/providers/app/theme_provider.dart';
import 'package:drama_now/providers/app/user_provider.dart';
import 'package:drama_now/services/accessory_service.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:drama_now/core/zt.dart';
import '../../test/support/audit_shot.dart';

Future<void> _loadFonts() async {
  const families = <String, List<String>>{
    'Inter': [
      'assets/fonts/Inter-Regular.ttf',
      'assets/fonts/Inter-Medium.ttf',
      'assets/fonts/Inter-SemiBold.ttf',
      'assets/fonts/Inter-Bold.ttf',
      'assets/fonts/Inter-ExtraBold.ttf',
    ],
    'MaterialIcons': [
      '/home/sandbox/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'
    ],
    'Roboto': [
      '/home/sandbox/flutter/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf'
    ],
  };
  for (final e in families.entries) {
    final loader = FontLoader(e.key);
    for (final p in e.value) {
      try {
        final bytes = File(p).readAsBytesSync();
        loader.addFont(Future.value(ByteData.view(bytes.buffer)));
      } catch (_) {}
    }
    await loader.load();
  }
}

Widget _wrap(Widget child) {
  final base = AppTheme.darkTheme;
  return ProviderScope(
    child: pv.MultiProvider(
      providers: [
        pv.ChangeNotifierProvider(create: (_) => ThemeProvider()),
        pv.ChangeNotifierProvider(create: (_) => UserProvider()),
        pv.ChangeNotifierProvider(create: (_) => LocaleProvider()),
        pv.ChangeNotifierProvider(create: (_) => CharacterService()),
        pv.ChangeNotifierProvider(create: (_) => AccessoryService()),
      ],
      child: Sizer(
        builder: (context, _, __) => MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: const Locale('en'),
          supportedLocales: const [Locale('en'), Locale('zh')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: base.copyWith(
            textTheme: base.textTheme
                .apply(fontFamily: 'Inter', fontFamilyFallback: ['NotoSansSC']),
          ),
          home: child,
        ),
      ),
    ),
  );
}

String _r(Rect? r) => r == null
    ? 'none'
    : 'x${r.left.toStringAsFixed(1)} y${r.top.toStringAsFixed(1)} '
        '${r.width.toStringAsFixed(1)}x${r.height.toStringAsFixed(1)}';

Rect? _rectOf(WidgetTester tester, Finder f) {
  final els = f.evaluate();
  if (els.isEmpty) return null;
  final b = els.first.renderObject;
  if (b is! RenderBox || !b.hasSize || !b.attached) return null;
  return b.localToGlobal(Offset.zero) & b.size;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await _loadFonts();
  });

  testWidgets('settings_switch_rows_320', (tester) async {
    ZT.code = 'en';
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final semantics = tester.ensureSemantics();

    await tester.pumpWidget(_wrap(const AppSettings()));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }

    // The frame is taken before any tap, so the pair shows the rows and not
    // the state my taps left behind.
    await writeAuditFrame(tester, '/tmp/audit/settings_rows_320.png');

    for (final label in const [
      'Autoplay next episode',
      'Keep screen on while watching',
      'Haptic feedback',
    ]) {
      final f = find.text(label);
      if (f.evaluate().isEmpty) {
        // Below the fold: bring it up.
        try {
          await tester.scrollUntilVisible(f, 240,
              scrollable: find.byType(Scrollable).first);
        } catch (_) {}
        await tester.pump(const Duration(milliseconds: 200));
      }
      if (f.evaluate().isEmpty) {
        print('SETTINGS "$label" not found');
        continue;
      }
      final textRect = _rectOf(tester, f);
      final rowRect =
          _rectOf(tester, find.ancestor(of: f, matching: find.byType(SettingsOpacityTap)));
      final rowFinder =
          find.ancestor(of: f, matching: find.byType(SettingsOpacityTap));
      final sw = rowFinder.evaluate().isEmpty
          ? find.byType(Switch)
          : find.descendant(of: rowFinder, matching: find.byType(Switch));
      final before = sw.evaluate().isEmpty
          ? null
          : (sw.evaluate().first.widget as Switch).value;
      // Tap the row's own text, well away from the switch.
      final centre = tester.getCenter(f);
      await tester.tapAt(Offset(textRect!.left + 12, centre.dy));
      await tester.pump(const Duration(milliseconds: 16));
      final immediately = sw.evaluate().isEmpty
          ? null
          : (sw.evaluate().first.widget as Switch).value;
      await tester.pump(const Duration(milliseconds: 400));
      final after = sw.evaluate().isEmpty
          ? null
          : (sw.evaluate().first.widget as Switch).value;
      print('SETTINGS "$label" text=${_r(textRect)} row=${_r(rowRect)} '
          'switches=${sw.evaluate().length} '
          'value $before -> $immediately -> $after '
          '${immediately != before ? 'ROW TOGGLES' : 'ROW DEAD'} '
          'saveFailToast=${find.text('Could not save autoplay setting').evaluate().length} '
          'exception=${tester.takeException()}');
      final data = tester.getSemantics(f).getSemanticsData();
      print('SETTINGS "$label" semantics label="${data.label}" '
          'toggled=${data.flagsCollection.isToggled} '
          'tappable=${data.flagsCollection.isEnabled}');
      // Put it back so the next row starts from the same state.
      await tester.tapAt(Offset(textRect.left + 12, centre.dy));
      await tester.pump(const Duration(milliseconds: 250));
    }

    print('SETTINGS exception=${tester.takeException()}');
    semantics.dispose();
    await tester.pumpWidget(const SizedBox.shrink());
  }, timeout: const Timeout(Duration(seconds: 120)));
}
