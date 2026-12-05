// ignore_for_file: invalid_use_of_visible_for_testing_member
// Getting Started's decorations (audit item 25b, taste): three crosses, two
// outlined circles and two dashes. This mounts the real screen at 320, prints
// each mark's rect, and renders the frame.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:sizer/sizer.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/services/onboarding_service.dart';
import 'package:drama_now/presentation/onboarding/getting_started_screen.dart';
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

void main() {
  testWidgets('getting_started_decor_320x568', (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await _loadFonts();
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    await OnboardingService.instance.reset();
    final base = ThemeData.light().copyWith(
      textTheme: ThemeData.light().textTheme.apply(
          fontFamily: 'Inter', fontFamilyFallback: const ['NotoSansSC']),
    );
    await tester.pumpWidget(Sizer(
      builder: (context, orientation, screenType) => MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: const Locale('en'),
        supportedLocales: const [Locale('en'), Locale('zh')],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: base,
        home: const GettingStartedScreen(),
      ),
    ));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    for (final k in [
      'deco-x-1',
      'deco-x-2',
      'deco-x-3',
      'deco-circle-1',
      'deco-circle-2',
      'deco-dash-1',
      'deco-dash-2',
    ]) {
      final f = find.byKey(ValueKey(k));
      if (f.evaluate().isEmpty) {
        debugPrint('DECO $k missing');
        continue;
      }
      final r = tester.getRect(f);
      debugPrint('DECO $k x${r.left.toStringAsFixed(1)}..${r.right.toStringAsFixed(1)} '
          'y${r.top.toStringAsFixed(1)}..${r.bottom.toStringAsFixed(1)} '
          '(${r.width.toStringAsFixed(1)}x${r.height.toStringAsFixed(1)})');
    }
    for (final e in find.byType(Text).evaluate().take(8)) {
      final t = e.widget as Text;
      final st = t.style ?? DefaultTextStyle.of(e).style;
      debugPrint('DECO font "${(t.data ?? '').split('\n').first}" '
          'family=${st.fontFamily} fallback=${st.fontFamilyFallback}');
    }
    debugPrint('DECO gf=${GoogleFonts.inter(fontSize: 12).fontFamily}');
    debugPrint('DECO exception=${tester.takeException()}');
    await writeAuditFrame(tester, '/tmp/audit/getting_started_320.png');
  }, timeout: const Timeout(Duration(seconds: 180)));
}
