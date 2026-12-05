// ignore_for_file: invalid_use_of_visible_for_testing_member
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/theme/app_theme.dart';
import 'package:drama_now/widgets/coin_face.dart';
import '../../test/support/audit_shot.dart';

Future<void> _loadFonts() async {
  const families = <String, List<String>>{
    'Inter': [
      'assets/fonts/Inter-Regular.ttf',
      'assets/fonts/Inter-Medium.ttf',
      'assets/fonts/Inter-SemiBold.ttf',
      'assets/fonts/Inter-Bold.ttf',
      'assets/fonts/Inter-ExtraBold.ttf',
      'assets/fonts/Inter-Black.ttf',
    ],
  };
  for (final e in families.entries) {
    final loader = FontLoader(e.key);
    for (final f in e.value) {
      try {
        final bytes = File(f).readAsBytesSync();
        loader.addFont(Future.value(ByteData.view(bytes.buffer)));
      } catch (err) {
        print('font load failed $f: $err');
      }
    }
    await loader.load();
  }
}

Future<void> _shot(WidgetTester tester, Size size, Widget child, String tag) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    child: Sizer(
      builder: (context, _, __) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.darkTheme,
        home: Scaffold(backgroundColor: const Color(0xFF120A0C), body: Center(child: child)),
      ),
    ),
  ));
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
  print('COIN $tag exception=${tester.takeException()}');
  await writeAuditFrame(tester, '/tmp/audit/coin_$tag.png');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await _loadFonts();
  });

  testWidgets('coin_sizes', (tester) async {
    await _shot(
        tester,
        const Size(320, 568),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: const [
          CoinFace(size: 108, count: 100),
          SizedBox(width: 12),
          CoinFace(size: 108, count: 1250),
          SizedBox(width: 12),
          CoinFace(size: 16, showMark: false),
        ]),
        'sizes');
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('coin_zoom', (tester) async {
    await _shot(tester, const Size(320, 568), const CoinFace(size: 300, count: 100), 'zoom');
  }, timeout: const Timeout(Duration(seconds: 90)));
}
