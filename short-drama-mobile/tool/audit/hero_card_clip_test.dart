// ignore_for_file: invalid_use_of_visible_for_testing_member

import 'dart:io';
import 'dart:typed_data';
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
import 'package:drama_now/theme/app_theme.dart';
import 'package:drama_now/widgets/tile_image.dart';
import '../../test/fixtures/fonts/cjk_coverage.dart';
import '../../test/support/audit_shot.dart';

/// A clip needs a frame rate and a length; both are constants here so the
/// encoder on the other side is told exactly what it is reading.
const int kFps = 20;
const Duration kClipLength = Duration(seconds: 6);
const Duration kLoop = Duration(seconds: 14);
const Size kView = Size(320, 470);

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
      final bytes = File(f).readAsBytesSync();
      loader.addFont(Future.value(ByteData.view(bytes.buffer)));
    }
    await loader.load();
  }
}

/// Fail loudly instead of painting an empty box. A frame with a missing glyph
/// looks like a layout defect in the card, and the last one cost a round trip
/// to find out it was the instrument.
void _requireGlyphs(String text) {
  final missing = <int>[];
  for (final r in text.runes) {
    if (r < 0x3000) continue; // Latin, digits and punctuation are Inter's.
    if (!cjkCoverage.contains(r)) missing.add(r);
  }
  if (missing.isNotEmpty) {
    throw StateError('CJK face is missing '
        '${missing.map((c) => 'U+${c.toRadixString(16).toUpperCase()}').join(', ')} '
        'from "$text"');
  }
}

const _zhTitle = '总裁的秘密新娘';

Widget _app(Widget Function() child, Locale locale, {bool still = false}) {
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
            data: MediaQuery.of(context).copyWith(disableAnimations: still),
            child: app!,
          ),
          home: Scaffold(
            backgroundColor: const Color(0xFF0E1016),
            body: child(),
          ),
        ),
      ),
    ),
  );
}

/// The card where it actually lives: the row underneath it is part of the
/// frame, because a card floating on black reads like a screenshot of a card
/// rather than a screen.
Widget _page() => SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FeaturedHeroCard(
              series: const SeriesModel(
                id: 's1',
                slug: 'ceo-secret-bride',
                title: _zhTitle,
                heroImageUrl: 'asset:assets/posters/p0001.jpg',
                genreName: '复仇',
                totalEpisodes: 60,
                isNew: true,
                ratingAvg: 9.2,
              ),
            ),
            SizedBox(height: 3.h),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                children: [
                  Text('热门推荐',
                      style: TextStyle(
                          fontFamily: 'Inter',
                          fontFamilyFallback: const ['NotoSansSC'],
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Colors.white)),
                ],
              ),
            ),
            SizedBox(height: 2.h),
            SizedBox(
              height: 22.h,
              child: Row(
                children: [
                  for (final p in ['p0002.jpg', 'p0003.jpg', 'p0004.jpg'])
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: TileImage(
                          imageUrl: 'asset:assets/posters/$p',
                          style: TileImageStyle.cover,
                          borderRadius: 12,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

Future<Uint8List> _raw(WidgetTester tester) async {
  final view = tester.binding.renderViews.first;
  final layer = view.debugLayer! as OffsetLayer;
  final out = await tester.runAsync(() async {
    final image = await layer.toImage(view.paintBounds, pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    image.dispose();
    return bytes!.buffer.asUint8List();
  });
  return out!;
}

Future<void> _clip(WidgetTester tester, {required bool still, required String tag}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  tester.view.physicalSize = kView;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  _requireGlyphs(_zhTitle);
  _requireGlyphs('热门推荐');
  await tester.pumpWidget(_app(_page, const Locale('zh'), still: still));
  // Warm pass: the poster decode lands after the first paint, and a clip that
  // opens on an empty card is a clip about loading, not about the card.
  await _raw(tester);
  // Three seconds of settling: the hero art and the three posters under it all
  // decode asynchronously, and one that pops in mid-clip is a distraction from
  // the card the clip is about.
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    if (i % 5 == 0) await _raw(tester);
  }
  print('CLIP $tag exception=${tester.takeException()}');
  final card = tester.getRect(find.byType(FeaturedHeroCard));
  print('CLIP $tag card ${card.width.toStringAsFixed(1)}x'
      '${card.height.toStringAsFixed(1)} at ${card.left.toStringAsFixed(1)},'
      '${card.top.toStringAsFixed(1)}');

  final frames = kFps * kClipLength.inSeconds;
  final step = Duration(
      microseconds: (kLoop.inMicroseconds / frames).round());
  final sink = BytesBuilder(copy: false);
  for (var i = 0; i < frames; i++) {
    await tester.pump(step);
    sink.add(await _raw(tester));
  }
  final out = '/tmp/audit/hero_clip_$tag.raw';
  File(out).writeAsBytesSync(sink.takeBytes());
  print('CLIP $tag wrote $out frames=$frames fps=$kFps '
      'size=${kView.width.toInt()}x${kView.height.toInt()} '
      'step_us=${step.inMicroseconds}');
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
  await writeAuditFrame(tester, '/tmp/audit/hero_clip_${tag}_last.png');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await _loadFonts();
  });

  testWidgets('clip_motion', (tester) async {
    await _clip(tester, still: false, tag: 'motion');
  }, timeout: const Timeout(Duration(seconds: 150)));

  testWidgets('clip_still', (tester) async {
    await _clip(tester, still: true, tag: 'still');
  }, timeout: const Timeout(Duration(seconds: 150)));
}
