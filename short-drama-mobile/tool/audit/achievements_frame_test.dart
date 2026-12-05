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
import 'package:drama_now/presentation/drama/widgets/viewer_badges_card.dart';
import 'package:drama_now/providers/app/locale_provider.dart';
import 'package:drama_now/providers/app/theme_provider.dart';
import 'package:drama_now/providers/app/user_provider.dart';
import 'package:drama_now/services/accessory_service.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/theme/app_theme.dart';
import '../../test/support/audit_shot.dart';

Future<void> _loadFonts() async {
  const families = <String, List<String>>{
    'NotoSansSC': ['test/fixtures/fonts/CjkTestSubset.ttf'],
    // The badges carry emoji; without a face that has them every one is a
    // tofu box and the frame lies about the card.
    // Material icons, or the chevron on the expander is a box.
    'MaterialIcons': [
      '/home/sandbox/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'
    ],
    'NotoColorEmoji': [
      '/home/sandbox/flutter/engine/src/flutter/txt/third_party/fonts/NotoColorEmoji.ttf'
    ],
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

Widget _app(Widget child, Locale locale, {double scale = 1.0}) {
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
                .apply(fontFamily: 'Inter', fontFamilyFallback: ['NotoSansSC', 'NotoColorEmoji']),
            primaryTextTheme: base.primaryTextTheme.apply(
                fontFamily: 'Inter', fontFamilyFallback: ['NotoSansSC', 'NotoColorEmoji']),
          ),
          builder: (context, app) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: app!,
          ),
          home: Scaffold(
            backgroundColor: const Color(0xFF0E1016),
            body: SingleChildScrollView(child: child),
          ),
        ),
      ),
    ),
  );
}

Future<void> _shot(WidgetTester tester, Size size, Locale locale, String tag, {double scale = 1.0}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_app(const ViewerBadgesCard(), locale, scale: scale));
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
  print('ACH $tag exception=${tester.takeException()}');
  print('ACH $tag lockIcons=${find.byIcon(Icons.lock_outline_rounded).evaluate().length}');
  print('ACH $tag expanders=${find.byKey(const Key('badges_expand')).evaluate().length}');
  for (final e in find.byType(Text).evaluate()) {
    final w = e.widget as Text;
    final b = e.renderObject as RenderBox?;
    if (b == null || !b.hasSize) continue;
    final o = b.localToGlobal(Offset.zero);
    print('ACH $tag "${w.data}" ${b.size.width.toStringAsFixed(1)}x'
        '${b.size.height.toStringAsFixed(1)} x=${o.dx.toStringAsFixed(1)}..'
        '${(o.dx + b.size.width).toStringAsFixed(1)} y=${o.dy.toStringAsFixed(1)}');
  }
  await writeAuditFrame(tester, '/tmp/audit/ach_$tag.png');
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _shotEarned(WidgetTester tester, Size size, Locale locale, String tag, {double scale = 1.0}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  // A viewer a few episodes in: 12 episodes, 6 favourites, 3 series, 75 minutes.
  await tester.pumpWidget(_app(
      const Padding(
        padding: EdgeInsets.all(16),
        child: ViewerBadgeArea(
            eps: 12, favs: 6, series: 3, mins: 75, foreground: Colors.white),
      ),
      locale, scale: scale));
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
  print('ACH $tag exception=${tester.takeException()}');
  print('ACH $tag lockIcons=${find.byIcon(Icons.lock_outline_rounded).evaluate().length}');
  print('ACH $tag expanders=${find.byKey(const Key('badges_expand')).evaluate().length}');
  for (final e in find.byType(Text).evaluate()) {
    final w = e.widget as Text;
    final b = e.renderObject as RenderBox?;
    if (b == null || !b.hasSize) continue;
    final o = b.localToGlobal(Offset.zero);
    print('ACH $tag "${w.data}" ${b.size.width.toStringAsFixed(1)}x'
        '${b.size.height.toStringAsFixed(1)} x=${o.dx.toStringAsFixed(1)}..'
        '${(o.dx + b.size.width).toStringAsFixed(1)} y=${o.dy.toStringAsFixed(1)}');
  }
  await writeAuditFrame(tester, '/tmp/audit/ach_$tag.png');
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await _loadFonts();
  });

  testWidgets('earn_320_en', (tester) async {
    await _shotEarned(tester, const Size(320, 568), const Locale('en'), 'earn_320_en');
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('earn_412_en', (tester) async {
    await _shotEarned(tester, const Size(412, 732), const Locale('en'), 'earn_412_en');
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('earn_320_zh', (tester) async {
    await _shotEarned(tester, const Size(320, 568), const Locale('zh'), 'earn_320_zh');
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('ach_320_en', (tester) async {
    await _shot(tester, const Size(320, 568), const Locale('en'), '320_en');
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('ach_320_zh', (tester) async {
    await _shot(tester, const Size(320, 568), const Locale('zh'), '320_zh');
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('earn_412_zh', (tester) async {
    await _shotEarned(tester, const Size(412, 732), const Locale('zh'), 'earn_412_zh');
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('earn_320_zh_200', (tester) async {
    await _shotEarned(tester, const Size(320, 568), const Locale('zh'),
        'earn_320_zh_200', scale: 2.0);
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('ach_412_zh', (tester) async {
    await _shot(tester, const Size(412, 732), const Locale('zh'), '412_zh');
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('ach_412_en', (tester) async {
    await _shot(tester, const Size(412, 732), const Locale('en'), '412_en');
  }, timeout: const Timeout(Duration(seconds: 90)));
}
