// ignore_for_file: invalid_use_of_visible_for_testing_member
// Rewards at 200% text: the draw pill and the check-in calendar.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/models/drama/reward_models.dart';
import 'package:drama_now/presentation/drama/daily_hub.dart';
import 'package:drama_now/presentation/drama/widgets/daily_checkin_strip.dart';
import '../../test/support/audit_shot.dart';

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

Future<void> _run(WidgetTester tester, double scale) async {
  tester.view.physicalSize = const Size(320, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final days = [
    for (var i = 1; i <= 7; i++)
      CheckinDay(dayIndex: i, coins: i == 7 ? 40 : 10, claimed: i < 3, isToday: i == 3),
  ];
  await tester.pumpWidget(Sizer(
    builder: (context, _, __) => MediaQuery(
      data: MediaQueryData(
          size: const Size(320, 1400), textScaler: TextScaler.linear(scale)),
      child: MaterialApp(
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
          backgroundColor: const Color(0xFF120A0A),
          body: ListView(children: [
            const DailyHubCard(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: DailyCheckinStrip(days: days, bonusCoins: 20),
            ),
          ]),
        ),
      ),
    ),
  ));
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
  final drawLabel = find.textContaining('Draw today');
  if (drawLabel.evaluate().isNotEmpty) {
    print('RW ${scale}x drawLabel ${_r(tester.getRect(drawLabel.first))}');
    final sized = find.ancestor(of: drawLabel.first, matching: find.byType(Text));
    print('RW ${scale}x labelWidgets=${sized.evaluate().length}');
  }
  final draw = find.byKey(const Key('fortune_draw'));
  if (draw.evaluate().isNotEmpty) {
    print('RW ${scale}x draw ${_r(tester.getRect(draw))}');
  }
  for (final e in find.byType(Text).evaluate()) {
    final t = e.widget as Text;
    final d = t.data ?? '';
    if (d.startsWith('+') || d.startsWith('Day')) {
      print('RW ${scale}x "$d" ${t.style?.fontSize?.toStringAsFixed(2)} ${_r(tester.getRect(find.byWidget(t)))}');
    }
  }
  print('RW ${scale}x exception=${tester.takeException()}');
  await writeAuditFrame(tester, '/tmp/audit/rewards_${scale.toStringAsFixed(1)}.png');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => _loadFonts());
  testWidgets('rewards_1_0', (tester) async => _run(tester, 1.0),
      timeout: const Timeout(Duration(seconds: 120)));
  testWidgets('rewards_2_0', (tester) async => _run(tester, 2.0),
      timeout: const Timeout(Duration(seconds: 120)));
}
