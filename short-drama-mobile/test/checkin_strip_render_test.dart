// The check-in strip's reward calendar (audit items 58 and 59): the bonus
// button's height and the smallest type in the app.
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/models/drama/reward_models.dart';
import 'package:drama_now/presentation/drama/widgets/daily_checkin_strip.dart';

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

Future<void> _run(WidgetTester tester, double w, double h) async {
  tester.view.physicalSize = Size(w, h);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final days = [
    for (var i = 1; i <= 7; i++)
      CheckinDay(dayIndex: i, coins: i == 7 ? 40 : 10, claimed: i < 3, isToday: i == 3),
  ];
  await tester.pumpWidget(Sizer(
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
      theme: ThemeData(useMaterial3: true, fontFamily: 'Inter'),
      home: Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: DailyCheckinStrip(days: days, bonusCoins: 20),
          ),
        ),
      ),
    ),
  ));
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
  final bonus = find.textContaining('Bonus');
  if (bonus.evaluate().isNotEmpty) {
    print('STRIP ${w.toInt()} bonusLabel ${_r(tester.getRect(bonus.first))}');
    final box = find.ancestor(of: bonus.first, matching: find.byType(Container));
    if (box.evaluate().isNotEmpty) {
      print('STRIP ${w.toInt()} bonusButton ${_r(tester.getRect(box.first))}');
    }
  }
  for (final e in find.byType(Text).evaluate().take(20)) {
    final t = e.widget as Text;
    final size = t.style?.fontSize;
    final r = tester.getRect(find.byWidget(t));
    print('STRIP ${w.toInt()} text "${t.data}" ${size == null ? '' : size.toStringAsFixed(2)} ${_r(r)}');
  }
  print('STRIP ${w.toInt()} exception=${tester.takeException()}');
  await expectLater(find.byType(MaterialApp),
      matchesGoldenFile('goldens_audit/checkin_strip_${w.toInt()}.png'));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => _loadFonts());
  testWidgets('strip_320', (tester) async => _run(tester, 320, 568),
      timeout: const Timeout(Duration(seconds: 120)));
  testWidgets('strip_412', (tester) async => _run(tester, 412, 824),
      timeout: const Timeout(Duration(seconds: 120)));
}
