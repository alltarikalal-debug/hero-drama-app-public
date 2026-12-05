// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/providers/app/locale_provider.dart';
import 'package:drama_now/providers/app/theme_provider.dart';
import 'package:drama_now/providers/app/user_provider.dart';
import 'package:drama_now/services/accessory_service.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/services/coin_bubble.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:drama_now/widgets/coin_bubble_layer.dart';
import '../../test/support/audit_shot.dart';

Future<void> _loadFonts() async {
  const families = <String, List<String>>{
    // A real CJK face, so a Chinese frame proves the glyphs and not the
    // harness. Without it every Chinese frame is tofu and reads as a defect.
    'NotoSansSC': ['test/fixtures/fonts/CjkTestSubset.ttf'],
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

Widget _app(Widget child, Locale locale, double scale) {
  final base = AppTheme.darkTheme;
  return ProviderScope(
    child: MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => UserProvider()),
        ChangeNotifierProvider(create: (_) => LocaleProvider()),
        ChangeNotifierProvider(create: (_) => CharacterService()),
        ChangeNotifierProvider(create: (_) => AccessoryService()),
      ],
      child: Sizer(
        builder: (context, _, __) => MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: locale,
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
            primaryTextTheme: base.primaryTextTheme.apply(
                fontFamily: 'Inter', fontFamilyFallback: ['NotoSansSC']),
          ),
          builder: (ctx, nav) => MediaQuery(
            data: MediaQuery.of(ctx).copyWith(textScaler: TextScaler.linear(scale)),
            child: nav ?? const SizedBox.shrink(),
          ),
          home: Scaffold(
            backgroundColor: const Color(0xFF150A10),
            body: Stack(children: [
              Positioned.fill(
                child: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF2A1018), Color(0xFF150A10)],
                    ),
                  ),
                ),
              ),
              child,
            ]),
          ),
        ),
      ),
    ),
  );
}

Future<void> _shot(WidgetTester tester, Size size, Locale locale, double scale,
    String tag) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final svc = CoinBubbleService();
  await tester.pumpWidget(_app(CoinBubbleLayer(service: svc), locale, scale));
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  svc.current.value = CoinBubble(
    id: 'audit-1',
    seriesId: 's1',
    title: 'The Substitute Bride',
    posterUrl: null,
    episodeNumber: 1,
    dropAt: DateTime.now().millisecondsSinceEpoch,
  );
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  print('BUBBLE $tag exception=${tester.takeException()}');
  for (final e in find.byType(Text).evaluate()) {
    final w = e.widget as Text;
    final b = e.renderObject as RenderBox?;
    if (b == null || !b.hasSize) continue;
    final o = b.localToGlobal(Offset.zero);
    print('BUBBLE $tag "${w.data}" box=${b.size.width.toStringAsFixed(1)}x'
        '${b.size.height.toStringAsFixed(1)} x=${o.dx.toStringAsFixed(1)}..'
        '${(o.dx + b.size.width).toStringAsFixed(1)} y=${o.dy.toStringAsFixed(1)}..'
        '${(o.dy + b.size.height).toStringAsFixed(1)} screen=${size.width}x${size.height}');
  }
  await writeAuditFrame(tester, '/tmp/audit/bubble_$tag.png');
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await _loadFonts();
  });

  testWidgets('bubble_320_en', (tester) async {
    await _shot(tester, const Size(320, 568), const Locale('en'), 1.0, '320_en');
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('bubble_412_en', (tester) async {
    await _shot(tester, const Size(412, 732), const Locale('en'), 1.0, '412_en');
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('bubble_320_zh', (tester) async {
    await _shot(tester, const Size(320, 568), const Locale('zh'), 1.0, '320_zh');
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('bubble_320_2x', (tester) async {
    await _shot(tester, const Size(320, 568), const Locale('en'), 2.0, '320_2x');
  }, timeout: const Timeout(Duration(seconds: 90)));
}
