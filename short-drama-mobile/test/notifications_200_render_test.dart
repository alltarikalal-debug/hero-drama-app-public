// Notifications at 1.0 and 2.0: the toolbar title was squeezed to a sliver
// by the "Mark all read" action.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/core/zt.dart';
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/notifications/notifications_screen.dart';

Future<void> _loadFonts() async {
  const families = <String, List<String>>{
    'Inter': [
      'assets/fonts/Inter-Regular.ttf',
      'assets/fonts/Inter-SemiBold.ttf',
      'assets/fonts/Inter-ExtraBold.ttf',
    ],
    'Inter_300': ['assets/fonts/Inter-Light.ttf'],
    'Inter_regular': ['assets/fonts/Inter-Regular.ttf'],
    'Inter_400': ['assets/fonts/Inter-Regular.ttf'],
    'Inter_500': ['assets/fonts/Inter-Medium.ttf'],
    'Inter_600': ['assets/fonts/Inter-SemiBold.ttf'],
    'Inter_700': ['assets/fonts/Inter-Bold.ttf'],
    'Inter_800': ['assets/fonts/Inter-ExtraBold.ttf'],
    'Cinzel_700': ['assets/fonts/Cinzel-Bold.ttf'],
    'MaterialIcons': [
      '/home/sandbox/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'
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

String _r(Rect r) =>
    'x${r.left.toStringAsFixed(1)}..${r.right.toStringAsFixed(1)} '
    'y${r.top.toStringAsFixed(1)}..${r.bottom.toStringAsFixed(1)} '
    '(${r.width.toStringAsFixed(1)}x${r.height.toStringAsFixed(1)})';

Future<void> _run(WidgetTester tester, double scale, String loc) async {
  tester.view.physicalSize = const Size(320, 568);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  if (loc == 'zh') ZT.code = 'zh';
  await tester.pumpWidget(ProviderScope(
    child: Sizer(
      builder: (_, __, ___) => MediaQuery(
        data: MediaQueryData(
            size: const Size(320, 568), textScaler: TextScaler.linear(scale)),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(useMaterial3: true, fontFamily: 'Inter'),
          locale: Locale(loc),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) {
            ZT.sync(context);
            return child!;
          },
          home: const NotificationsScreen(),
        ),
      ),
    ),
  ));
  // The inbox load resolves off the test clock (mock API fallback), so give it
  // real time before pumping frames.
  for (var i = 0; i < 40; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump(const Duration(milliseconds: 100));
    if (find.text('Welcome to HERO DRAMA!').evaluate().isNotEmpty) break;
  }
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
  for (final e in tester.allRenderObjects.whereType<RenderParagraph>()) {
    final txt = e.text.toPlainText();
    if (txt.isEmpty) continue;
    final box = e.localToGlobal(Offset.zero) & e.size;
    print('NOT ${scale}x $loc "$txt" ${_r(box)} exceeded=${e.didExceedMaxLines}');
  }
  print('NOT ${scale}x $loc exception=${tester.takeException()}');
  await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile(
          'goldens_audit/notifications_${loc}_${scale.toStringAsFixed(1)}.png'));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => _loadFonts());
  // Both scales in one test: the mock inbox load caches across tests, so a
  // second testWidgets would sit on the loading spinner.
  testWidgets('notifications_1_0_and_2_0', (tester) async {
    await _run(tester, 1.0, 'en');
    await _run(tester, 2.0, 'en');
    await _run(tester, 2.0, 'zh');
  }, timeout: const Timeout(Duration(seconds: 180)));
}
