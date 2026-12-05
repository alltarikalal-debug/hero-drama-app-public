// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/models/drama/series_model.dart';
import 'package:drama_now/presentation/drama/widgets/featured_hero_card.dart';
import 'package:drama_now/providers/app/locale_provider.dart';
import 'package:drama_now/providers/app/theme_provider.dart';
import 'package:drama_now/providers/app/user_provider.dart';
import 'package:drama_now/services/accessory_service.dart';
import 'package:drama_now/services/character/character_service.dart';
import 'package:drama_now/services/media/weather_service.dart';
import 'package:drama_now/theme/app_theme.dart';
import 'package:drama_now/widgets/tile_image.dart';
import '../../test/support/audit_shot.dart';

Future<void> _loadFonts() async {
  const families = <String, List<String>>{
    'NotoSansSC': ['test/fixtures/fonts/CjkTestSubset.ttf'],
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

SeriesModel _series(Locale locale) => SeriesModel(
      id: 's1',
      slug: 'ceo-secret-bride',
      title: locale.languageCode == 'zh' ? '总裁的秘密新娘' : "The CEO's Secret Bride",
      heroImageUrl: 'asset:assets/posters/p0001.jpg',
      genreName: locale.languageCode == 'zh' ? '复仇' : 'Revenge',
      totalEpisodes: 60,
      isNew: true,
      ratingAvg: 9.2,
    );

Widget _app(Widget child, Locale locale, {bool still = false}) {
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
            textTheme: base.textTheme.apply(
                fontFamily: 'Inter',
                fontFamilyFallback: ['NotoSansSC', 'NotoColorEmoji']),
            primaryTextTheme: base.primaryTextTheme.apply(
                fontFamily: 'Inter',
                fontFamilyFallback: ['NotoSansSC', 'NotoColorEmoji']),
          ),
          builder: (context, app) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(disableAnimations: still),
            child: app!,
          ),
          home: Scaffold(
            backgroundColor: const Color(0xFF0E1016),
            body: SingleChildScrollView(
              child: Padding(padding: const EdgeInsets.all(8), child: child),
            ),
          ),
        ),
      ),
    ),
  );
}

Future<List<int>> _frame(WidgetTester tester) async {
  final view = tester.binding.renderViews.first;
  final layer = view.debugLayer! as OffsetLayer;
  // Encoding needs a real async gap: inside the fake-async zone the future
  // never completes and the test sits there until it times out.
  final out = await tester.runAsync(() async {
    final image = await layer.toImage(view.paintBounds, pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return bytes!.buffer.asUint8List();
  });
  return out!;
}

void _boxes(WidgetTester tester, String tag) {
  final card = tester.getRect(find.byType(FeaturedHeroCard));
  final art = tester.getRect(find.byType(TileImage));
  print('HERO $tag card ${card.width.toStringAsFixed(1)}x'
      '${card.height.toStringAsFixed(1)} at ${card.left.toStringAsFixed(1)},'
      '${card.top.toStringAsFixed(1)}');
  print('HERO $tag art ${art.width.toStringAsFixed(1)}x'
      '${art.height.toStringAsFixed(1)} at ${art.left.toStringAsFixed(1)},'
      '${art.top.toStringAsFixed(1)}  drift dx=${(art.left - card.left).toStringAsFixed(2)} '
      'dy=${(art.top - card.top).toStringAsFixed(2)}');
}

Future<void> _shot(WidgetTester tester, Size size, Locale locale, String tag,
    {bool still = false}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_app(FeaturedHeroCard(series: _series(locale)),
      locale, still: still));
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  // The first capture after the asset image is asked for comes back before the
  // art has decoded, so a warm pass is thrown away: without it the "after"
  // frame differs from the "before" because the picture arrived, not because
  // anything moved, and the pair proves nothing.
  await _frame(tester);
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  print('HERO $tag exception=${tester.takeException()} calm=${WeatherService.instance.calm}');
  final a = await _frame(tester);
  _boxes(tester, '${tag}_a');
  if (Platform.environment['AUDIT_FRAMES'] == '1') {
    File('/tmp/audit/hero_${tag}_a.png').writeAsBytesSync(a);
  }
  // A quarter of the 14s loop: a quarter cycle is the largest displacement the
  // drift produces, so the two frames are the furthest apart they get.
  await tester.pump(const Duration(milliseconds: 3500));
  final b = await _frame(tester);
  _boxes(tester, '${tag}_b');
  if (Platform.environment['AUDIT_FRAMES'] == '1') {
    File('/tmp/audit/hero_${tag}_b.png').writeAsBytesSync(b);
  }
  var same = a.length == b.length;
  if (same) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) {
        same = false;
        break;
      }
    }
  }
  print('HERO $tag frames_identical=$same (still=$still)');
  await writeAuditFrame(tester, '/tmp/audit/hero_$tag.png');
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
}

bool _eq(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await _loadFonts();
  });

  testWidgets('hero_320_en', (tester) async {
    await _shot(tester, const Size(320, 568), const Locale('en'), '320_en');
  }, timeout: const Timeout(Duration(seconds: 12)));

  testWidgets('hero_412_en', (tester) async {
    await _shot(tester, const Size(412, 732), const Locale('en'), '412_en');
  }, timeout: const Timeout(Duration(seconds: 12)));

  testWidgets('hero_320_zh', (tester) async {
    await _shot(tester, const Size(320, 568), const Locale('zh'), '320_zh');
  }, timeout: const Timeout(Duration(seconds: 12)));

  testWidgets('hero_412_zh', (tester) async {
    await _shot(tester, const Size(412, 732), const Locale('zh'), '412_zh');
  }, timeout: const Timeout(Duration(seconds: 12)));

  // The rest pose must be the card it was before the motion existed: a fresh
  // card with motion off is the reference, and the card after a full run has
  // to match it pixel for pixel. Dust left on a resting card is the failure
  // this case exists to catch.
  testWidgets('hero_rest_is_clean_320', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(
        FeaturedHeroCard(series: _series(const Locale('zh'))), const Locale('zh'),
        still: true));
    // Long enough for the poster to decode: a reference card with no art
    // compares black against art and proves nothing.
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final clean = await _frame(tester);
    final rect = tester.getRect(find.byType(FeaturedHeroCard));
    print('HERO rest card ${rect.width.toStringAsFixed(1)}x'
        '${rect.height.toStringAsFixed(1)} at ${rect.left.toStringAsFixed(1)},'
        '${rect.top.toStringAsFixed(1)}');
    // A new state, so the card runs its own life from the start.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pumpWidget(
        _app(FeaturedHeroCard(series: _series(const Locale('zh'))), const Locale('zh')));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await _frame(tester);
    for (var i = 0; i < 44; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final mid = await _frame(tester);
    for (var i = 0; i < 120; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final rested = await _frame(tester);
    if (Platform.environment['AUDIT_FRAMES'] == '1') {
      File('/tmp/audit/hero_clean_320.png').writeAsBytesSync(clean);
      File('/tmp/audit/hero_mid2_320.png').writeAsBytesSync(mid);
      File('/tmp/audit/hero_rested2_320.png').writeAsBytesSync(rested);
    }
    print('HERO rest mid_vs_clean=${!_eq(mid, clean)} '
        'rested_vs_clean=${_eq(rested, clean)} '
        'scheduled=${tester.binding.hasScheduledFrame}');
  }, timeout: const Timeout(Duration(seconds: 30)));

  testWidgets('hero_settles_320', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(
        FeaturedHeroCard(series: _series(const Locale('zh'))), const Locale('zh')));
    // Warm the poster first: a capture taken before the art decodes shows a
    // black card and proves nothing about the motion.
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await _frame(tester);
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final one = await _frame(tester);
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final five = await _frame(tester);
    // Past the end of the run it must be at rest, and stay there.
    for (var i = 0; i < 120; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final rested = await _frame(tester);
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final later = await _frame(tester);
    if (Platform.environment['AUDIT_FRAMES'] == '1') {
      File('/tmp/audit/hero_after1s_320.png').writeAsBytesSync(one);
      File('/tmp/audit/hero_after5s_320.png').writeAsBytesSync(five);
      File('/tmp/audit/hero_rested_320.png').writeAsBytesSync(rested);
    }
    print('SETTLE one_five=${!_eq(one, five)} five_rested=${!_eq(five, rested)} '
        'rested_later=${_eq(rested, later)} '
        'scheduled=${tester.binding.hasScheduledFrame}');
  }, timeout: const Timeout(Duration(seconds: 12)));
}

String _h(List<int> b) {
  var x = 0x811c9dc5;
  for (final v in b) {
    x = (x ^ v) * 0x01000193 & 0xffffffff;
  }
  return x.toRadixString(16);
}
