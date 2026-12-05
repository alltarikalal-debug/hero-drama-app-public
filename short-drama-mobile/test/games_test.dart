
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/providers/app/theme_provider.dart';
import 'package:drama_now/providers/app/user_provider.dart';
import 'package:drama_now/providers/app/locale_provider.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/services/accessory_service.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:drama_now/routes/app_routes.dart';
import 'package:drama_now/widgets/coin_bubble_layer.dart';
import 'package:drama_now/presentation/snake/snake_screen.dart';
import 'package:drama_now/presentation/match3/match3_screen.dart';
import 'package:drama_now/services/coin_bubble.dart';

Future<void> _loadFonts() async {
  const families = <String, List<String>>{
    'Inter': [
      'assets/fonts/Inter-Regular.ttf',
      'assets/fonts/Inter-Medium.ttf',
      'assets/fonts/Inter-SemiBold.ttf',
      'assets/fonts/Inter-Bold.ttf',
      'assets/fonts/Inter-ExtraBold.ttf',
      'assets/fonts/Inter-Black.ttf',
      'assets/fonts/Inter-Light.ttf',
    ],
    'PlayfairDisplay': ['assets/fonts/PlayfairDisplay-Bold.ttf'],
    'Cinzel': ['assets/fonts/Cinzel-Regular.ttf', 'assets/fonts/Cinzel-Bold.ttf'],
    'Poppins': ['assets/fonts/Poppins-ExtraBold.ttf'],
    'JetBrainsMono': [
      'assets/fonts/JetBrainsMono-Regular.ttf',
      'assets/fonts/JetBrainsMono-SemiBold.ttf'
    ],
    'MaterialIcons': [
      '/home/sandbox/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'
    ],
    'Roboto': [
      '/home/sandbox/flutter/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf'
    ],
    'NotoSansSC': ['/tmp/fonts/nsc.otf'],
  };
  for (final e in families.entries) {
    final loader = FontLoader(e.key);
    var added = 0;
    for (final p in e.value) {
      try {
        final bytes = File(p).readAsBytesSync();
        loader.addFont(Future.value(ByteData.view(bytes.buffer)));
        added++;
      } catch (err) {
        print('font load failed $p: $err');
      }
    }
    if (added > 0) {
      try {
        await loader.load();
      } catch (err) {
        print('font family ${e.key} register failed: $err');
      }
    }
  }
}

Widget _wrap(Widget child, Locale locale, double scale) {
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
          home: child,
          routes: Map<String, WidgetBuilder>.fromEntries(
              AppRoutes.routes.entries.where((e) => e.key != '/')),
        ),
      ),
    ),
  );
}



void _dumpRules(WidgetTester tester, String tag, double screenH) {
  var found = 0;
  for (final e in find.byType(Text).evaluate()) {
    final w = e.widget as Text;
    final data = w.data ?? '';
    if (!data.contains('firecracker')) continue;
    final b = e.renderObject as RenderBox?;
    if (b == null || !b.hasSize) continue;
    final o = b.localToGlobal(Offset.zero);
    final bottom = o.dy + b.size.height;
    found++;
    print('RULES $tag top=${o.dy.toStringAsFixed(1)} h=${b.size.height.toStringAsFixed(1)} '
        'bottom=${bottom.toStringAsFixed(1)} screen=$screenH '
        'cut=${(bottom - screenH).toStringAsFixed(1)} maxLines=${w.maxLines}');
  }
  if (found == 0) print('RULES $tag not found');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async { await _loadFonts(); });

  testWidgets('g_snake_568_en', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_wrap(DefaultTextStyle(style: AppTheme.darkTheme.textTheme.bodyMedium!.copyWith(fontFamily: 'Inter', fontFamilyFallback: const ['NotoSansSC']), child: const SnakeScreen()), const Locale('en'), 1.0));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    final tEl = find.text('Snake').evaluate();
    if (tEl.isNotEmpty) {
      final w = tEl.first.widget as Text;
      print('STYLE text=${w.style}');
      print('STYLE default=${DefaultTextStyle.of(tEl.first).style.fontFamily} / ${DefaultTextStyle.of(tEl.first).style.fontSize}');
    } else {
      print('STYLE no Snake text found');
    }
    final t2 = find.textContaining('SCORE').evaluate();
    if (t2.isNotEmpty) {
      final w2 = t2.first.widget as Text;
      print('STYLE score=${w2.style}');
      print('STYLE scoreDefault=${DefaultTextStyle.of(t2.first).style.fontFamily}');
    }
    for (final e in find.byType(SizedBox).evaluate()) {
      final b = e.renderObject as RenderBox?;
      if (b == null || !b.hasSize) continue;
      if (b.size.width >= 40 && b.size.width <= 60 && b.size.height == b.size.width) {
        print('SNAKE control ${b.size} at ${b.localToGlobal(Offset.zero)}');
      }
    }
    await expectLater(find.byType(MaterialApp).first,
        matchesGoldenFile('goldens_audit/g_snake_start_320_en.png'));
    for (final e in find.byType(AspectRatio).evaluate()) {
      final w = e.widget as AspectRatio;
      final b = e.renderObject as RenderBox?;
      print('AR aspect=${w.aspectRatio} size=${b?.size} at=${b?.localToGlobal(Offset.zero)}');
    }
    for (final e in find.byType(CustomPaint).evaluate()) {
      final b = e.renderObject as RenderBox?;
      if (b == null || !b.hasSize) continue;
      if (b.size.width > 200 && b.size.height > 150) {
        print('PAINTBOX size=${b.size} at=${b.localToGlobal(Offset.zero)}');
      }
    }
    final c = tester.getCenter(find.byType(SnakeScreen));
    await tester.dragFrom(c, const Offset(45, 0));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await expectLater(find.byType(MaterialApp).first,
        matchesGoldenFile('goldens_audit/g_snake_play_320_en.png'));
    for (var k = 0; k < 40; k++) {
      await tester.dragFrom(c, const Offset(45, 0));
      await tester.pump(const Duration(milliseconds: 250));
    }
    await expectLater(find.byType(MaterialApp).first,
        matchesGoldenFile('goldens_audit/g_snake_over_320_en.png'));
  }, timeout: const Timeout(Duration(seconds: 180)));

testWidgets('g_snake_320_en', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_wrap(DefaultTextStyle(style: AppTheme.darkTheme.textTheme.bodyMedium!.copyWith(fontFamily: 'Inter', fontFamilyFallback: const ['NotoSansSC']), child: const SnakeScreen()), const Locale('en'), 1.0));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    final tEl = find.text('Snake').evaluate();
    if (tEl.isNotEmpty) {
      final w = tEl.first.widget as Text;
      print('STYLE text=${w.style}');
      print('STYLE default=${DefaultTextStyle.of(tEl.first).style.fontFamily} / ${DefaultTextStyle.of(tEl.first).style.fontSize}');
    } else {
      print('STYLE no Snake text found');
    }
    final t2 = find.textContaining('SCORE').evaluate();
    if (t2.isNotEmpty) {
      final w2 = t2.first.widget as Text;
      print('STYLE score=${w2.style}');
      print('STYLE scoreDefault=${DefaultTextStyle.of(t2.first).style.fontFamily}');
    }
    for (final e in find.byType(SizedBox).evaluate()) {
      final b = e.renderObject as RenderBox?;
      if (b == null || !b.hasSize) continue;
      if (b.size.width >= 40 && b.size.width <= 60 && b.size.height == b.size.width) {
        print('SNAKE control ${b.size} at ${b.localToGlobal(Offset.zero)}');
      }
    }
    await expectLater(find.byType(MaterialApp).first,
        matchesGoldenFile('goldens_audit/g_snake_start_320_en.png'));
    final c = tester.getCenter(find.byType(SnakeScreen));
    await tester.dragFrom(c, const Offset(45, 0));
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await expectLater(find.byType(MaterialApp).first,
        matchesGoldenFile('goldens_audit/g_snake_play_320_en.png'));
    for (var k = 0; k < 40; k++) {
      await tester.dragFrom(c, const Offset(45, 0));
      await tester.pump(const Duration(milliseconds: 250));
    }
    await expectLater(find.byType(MaterialApp).first,
        matchesGoldenFile('goldens_audit/g_snake_over_320_en.png'));
  }, timeout: const Timeout(Duration(seconds: 180)));

  testWidgets('g_match3_320_en', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_wrap(DefaultTextStyle(style: AppTheme.darkTheme.textTheme.bodyMedium!.copyWith(fontFamily: 'Inter', fontFamilyFallback: const ['NotoSansSC']), child: const Match3Screen()), const Locale('en'), 1.0));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    await expectLater(find.byType(MaterialApp).first,
        matchesGoldenFile('goldens_audit/g_match3_start_320_en.png'));
    final c = tester.getCenter(find.byType(Match3Screen));
    final cell = Offset(c.dx - 30, c.dy);
    await tester.tapAt(cell);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tapAt(cell + const Offset(38, 0));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
    await expectLater(find.byType(MaterialApp).first,
        matchesGoldenFile('goldens_audit/g_match3_play_320_en.png'));
    for (var m = 0; m < 24; m++) {
      await tester.tapAt(cell + Offset((m % 3) * 38, (m % 4) * 38));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.tapAt(cell + Offset((m % 3) * 38 + 38, (m % 4) * 38));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 150));
      }
    }
    await expectLater(find.byType(MaterialApp).first,
        matchesGoldenFile('goldens_audit/g_match3_over_320_en.png'));
  }, timeout: const Timeout(Duration(seconds: 240)));

  testWidgets('m3cap_568', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_wrap(DefaultTextStyle(style: AppTheme.darkTheme.textTheme.bodyMedium!.copyWith(fontFamily: 'Inter', fontFamilyFallback: const ['NotoSansSC']), child: const Match3Screen()), const Locale('en'), 1.0));
    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    _dumpRules(tester, 'm3cap_568', 568);
    await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens_audit/m3cap_568.png'));
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('m3cap_544', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tester.view.physicalSize = const Size(320, 544);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_wrap(DefaultTextStyle(style: AppTheme.darkTheme.textTheme.bodyMedium!.copyWith(fontFamily: 'Inter', fontFamilyFallback: const ['NotoSansSC']), child: const Match3Screen()), const Locale('en'), 1.0));
    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    _dumpRules(tester, 'm3cap_544', 544);
    await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens_audit/m3cap_544.png'));
  }, timeout: const Timeout(Duration(seconds: 120)));

  testWidgets('m3cap_568_200', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_wrap(DefaultTextStyle(style: AppTheme.darkTheme.textTheme.bodyMedium!.copyWith(fontFamily: 'Inter', fontFamilyFallback: const ['NotoSansSC']), child: const Match3Screen()), const Locale('en'), 2.0));
    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    _dumpRules(tester, 'm3cap_568_200', 568);
    await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens_audit/m3cap_568_200.png'));
  }, timeout: const Timeout(Duration(seconds: 120)));

  // Audit item 29c: at 320 the unbreakable-rules caption holds three lines and
  // reports didExceedMaxLines, so the last two rules never appear. Rendered at
  // 320x640 to match the rebase frames, with the app's own fonts loaded.
  testWidgets('m3cap_646_320', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_wrap(DefaultTextStyle(style: AppTheme.darkTheme.textTheme.bodyMedium!.copyWith(fontFamily: 'Inter', fontFamilyFallback: const ['NotoSansSC']), child: const Match3Screen()), const Locale('en'), 1.0));
    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    _dumpRules(tester, 'm3cap_646_320', 640);
    for (final e in find.byType(Text).evaluate()) {
      final w = e.widget as Text;
      final data = w.data ?? '';
      if (!data.contains('firecracker')) continue;
      final b = e.renderObject as RenderBox?;
      if (b == null || !b.hasSize) continue;
      final o = b.localToGlobal(Offset.zero);
      final tp = TextPainter(
        text: TextSpan(
            text: data,
            style: (w.style ?? const TextStyle()).copyWith(fontSize: 11, height: 1.25)),
        textDirection: TextDirection.ltr,
        maxLines: w.maxLines,
        textScaler: TextScaler.noScaling,
      )..layout(maxWidth: b.size.width);
      final lines = tp.computeLineMetrics();
      print('RULES m3cap_646_320 box=${o.dx.toStringAsFixed(1)},${o.dy.toStringAsFixed(1)} '
          'w=${b.size.width.toStringAsFixed(1)} h=${b.size.height.toStringAsFixed(1)} '
          'total_chars=${data.length} lines_rendered=${lines.length} didExceed=${tp.didExceedMaxLines}');
      tp.dispose();
    }
    await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens_audit/m3cap_646_320.png'));
  }, timeout: const Timeout(Duration(seconds: 120)));

  // Audit item 29c, the case that may actually exist: the same caption at 200%
  // text scale, where three lines cannot hold five rules.
  testWidgets('m3cap_646_320_200', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_wrap(DefaultTextStyle(style: AppTheme.darkTheme.textTheme.bodyMedium!.copyWith(fontFamily: 'Inter', fontFamilyFallback: const ['NotoSansSC']), child: const Match3Screen()), const Locale('en'), 2.0));
    for (var i = 0; i < 14; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    _dumpRules(tester, 'm3cap_646_320_200', 640);
    for (final e in find.byType(RichText).evaluate()) {
      final rp = e.renderObject;
      if (rp is! RenderParagraph) continue;
      final txt = rp.text.toPlainText();
      if (!txt.contains('firecracker')) continue;
      final boxes = rp.getBoxesForSelection(
          TextSelection(baseOffset: 0, extentOffset: txt.length));
      final tops = <double>{};
      for (final b in boxes) {
        tops.add(double.parse(b.top.toStringAsFixed(1)));
      }
      print('PARA m3cap_646_320_200 size=${rp.size.width.toStringAsFixed(1)}x${rp.size.height.toStringAsFixed(1)} '
          'chars=${txt.length} lines=${tops.length} didExceed=${rp.didExceedMaxLines} '
          'lineTops=${tops.toList().join(",")}');
    }
    await expectLater(find.byType(MaterialApp).first, matchesGoldenFile('goldens_audit/m3cap_646_320_200.png'));
  }, timeout: const Timeout(Duration(seconds: 120)));
}
